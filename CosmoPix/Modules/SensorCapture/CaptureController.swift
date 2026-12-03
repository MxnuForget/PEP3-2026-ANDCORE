//
//  CaptureController.swift
//  CosmoPix — Módulo 1: Sensor Capture
//
//  Orquesta una sesión experimental: crea la carpeta, arranca la cámara,
//  recibe estadísticas en vivo, controla el tiempo límite y guarda el resumen.
//  Vive en el hilo principal (estado de la interfaz); el trabajo pesado ocurre
//  en las colas de CaptureEngine y SessionRecorder.
//

import AVFoundation
import Foundation
import Observation
import UIKit

@Observable
final class CaptureController {
    enum Phase: Equatable {
        case idle, starting, running, stopping
        case failed(String)
    }

    /// Luminancia media por encima de la cual se sospecha que entra luz (0–255).
    /// Valor heurístico: hay que calibrarlo con datos reales del dispositivo.
    static let lightLeakThreshold: Float = 25

    /// Frames iniciales en los que la cámara aún no aplica el modo manual (medido: ~8).
    static let settlingFrames = 10

    private(set) var phase: Phase = .idle
    private(set) var current: ExperimentSession?
    private(set) var frames = 0
    private(set) var dropped = 0
    private(set) var saved = 0
    private(set) var lastMean: Float = 0
    private(set) var lastMax: Float = 0
    private(set) var lastExposure: Double?
    private(set) var lastISO: Double?
    private(set) var now = Date()
    /// Eventos candidatos encontrados en vivo (antes de reclasificar píxeles calientes al final).
    private(set) var candidates = 0
    private(set) var analyzed = 0

    /// Vista en vivo: última miniatura del sensor y eventos recientes (posición normalizada).
    struct LiveMarker: Identifiable {
        let id: Int
        let point: CGPoint
        let date: Date
    }
    private(set) var liveImage: CGImage?
    private(set) var liveBlock = 8
    private(set) var liveMarkers: [LiveMarker] = []
    /// Segundos que un evento sigue marcado en la vista en vivo.
    static let markerLifetime: TimeInterval = 20

    var isRunning: Bool { phase == .running }
    var isBusy: Bool { phase == .starting || phase == .stopping }
    var elapsed: TimeInterval { current.map { now.timeIntervalSince($0.startDate) } ?? 0 }
    var lightLeakSuspected: Bool { isRunning && frames > 0 && lastMean > Self.lightLeakThreshold }

    /// La exposición real del frame (EXIF) difiere más de un 5 % de la aplicada:
    /// la cámara no está respetando el modo manual y esos frames no son comparables.
    var exposureMismatch: Bool {
        // Los primeros frames llegan con la autoexposición mientras la cámara aplica el modo manual.
        guard isRunning, frames > Self.settlingFrames, let real = lastExposure, let target = current?.settings.exposureSeconds, target > 0 else { return false }
        return abs(real - target) / target > 0.05
    }

    private let engine = CaptureEngine()
    private var recorder: SessionRecorder?
    private weak var store: SessionStore?
    private var ticker: Task<Void, Never>?
    private var maxDuration: TimeInterval = 0
    private var observers: [any NSObjectProtocol] = []

    func start(config: CaptureConfiguration, detection: DetectionParameters = DetectionParameters(),
               thermalState: String, store: SessionStore) async {
        switch phase {
        case .idle, .failed: break
        default: return
        }
        phase = .starting
        self.store = store
        frames = 0; dropped = 0; saved = 0; candidates = 0; analyzed = 0
        lastMean = 0; lastMax = 0; lastExposure = nil; lastISO = nil
        liveImage = nil; liveMarkers = []

        let startDate = Date()
        let directoryName = SessionStore.makeDirectoryName(for: startDate)
        let directory = SessionStore.rootURL.appending(path: directoryName, directoryHint: .isDirectory)

        do {
            let target = min(config.exposureSeconds, CaptureEngine.maxStableExposureSeconds)
            let recorder = try SessionRecorder(directory: directory, saveEvery: config.saveEveryNthFrame,
                                               targetExposure: target, detection: detection)
            self.recorder = recorder

            // El controlador vive toda la app; engine.stop() suelta estos closures.
            let controller = self
            let applied = try await engine.start(
                config: config,
                onFrame: { sampleBuffer in
                    guard let stats = recorder.process(sampleBuffer) else { return }
                    Task { @MainActor in controller.apply(stats) }
                },
                onDrop: {
                    Task { @MainActor in controller.dropped += 1 }
                }
            )

            let session = ExperimentSession(
                id: UUID(),
                directoryName: directoryName,
                startDate: startDate,
                appVersion: Bundle.main.versionLabel,
                deviceModel: DeviceInfo.machineIdentifier,
                systemVersion: UIDevice.current.systemVersion,
                requestedExposureSeconds: config.exposureSeconds,
                settings: applied,
                saveEveryNthFrame: config.saveEveryNthFrame,
                thermalStateStart: thermalState
            )
            try SessionStore.write(session)   // queda registrada aunque la app se cierre
            current = session
            now = Date()
            maxDuration = TimeInterval(config.maxDurationMinutes * 60)
            UIApplication.shared.isIdleTimerDisabled = true
            observeInterruptions()
            startTicker()
            phase = .running
            store.reload()
        } catch {
            await engine.stop()
            recorder = nil
            try? FileManager.default.removeItem(at: directory)
            phase = .failed(error.localizedDescription)
        }
    }

    func stop(reason: String, thermalState: String) async {
        guard phase == .running, var session = current, let recorder else { return }
        phase = .stopping
        ticker?.cancel()
        removeObservers()

        await engine.stop()
        let summary = await recorder.finish()

        session.endDate = Date()
        session.endReason = reason
        session.thermalStateEnd = thermalState
        session.frameCount = summary.frameCount
        session.savedFrameCount = summary.savedCount
        session.droppedFrameCount = dropped
        session.meanLuminance = summary.meanLuminance
        session.maxLuminance = summary.maxLuminance
        session.detection = summary.detection
        try? SessionStore.write(session)

        current = session
        self.recorder = nil
        UIApplication.shared.isIdleTimerDisabled = false
        store?.reload()
        phase = .idle
    }

    // MARK: - Privado

    private func apply(_ stats: FrameStats) {
        frames = stats.index + 1
        lastMean = stats.mean
        lastMax = stats.max
        lastExposure = stats.exposureSeconds
        lastISO = stats.iso
        if stats.saved { saved += 1 }
        if stats.analyzed { analyzed += 1 }
        candidates += stats.newCandidates
        if let preview = stats.preview {
            liveImage = Self.makeImage(preview)
            liveBlock = preview.block
        }
        let date = Date()
        liveMarkers.removeAll { date.timeIntervalSince($0.date) > Self.markerLifetime }
        for point in stats.eventPositions {
            liveMarkers.append(LiveMarker(id: candidates * 1000 + liveMarkers.count, point: point, date: date))
        }
        if stats.newCandidates > 0 {
            print("[CosmoPix] frame \(stats.index): \(stats.newCandidates) candidato(s), max=\(stats.max)")
        }
        if stats.index < 10 || stats.index % 30 == 0 {
            print("[CosmoPix] frame \(stats.index): exp=\(stats.exposureSeconds ?? -1) s ISO=\(stats.iso ?? -1) media=\(stats.mean) max=\(stats.max)")
        }
    }

    private static func makeImage(_ preview: LivePreview) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(preview.pixels) as CFData) else { return nil }
        return CGImage(width: preview.width, height: preview.height, bitsPerComponent: 8, bitsPerPixel: 8,
                       bytesPerRow: preview.width, space: CGColorSpaceCreateDeviceGray(),
                       bitmapInfo: CGBitmapInfo(rawValue: 0), provider: provider, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)
    }

    private func startTicker() {
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                self.now = Date()
                if self.maxDuration > 0, self.elapsed >= self.maxDuration {
                    await self.stop(reason: "Duración programada alcanzada",
                                    thermalState: ProcessInfo.processInfo.thermalState.label)
                    return
                }
            }
        }
    }

    /// iOS interrumpe la cámara si la app pasa a segundo plano o hay una llamada.
    /// En ese caso la sesión se cierra y queda registrado el motivo.
    private func observeInterruptions() {
        let center = NotificationCenter.default
        let names = [AVCaptureSession.wasInterruptedNotification, AVCaptureSession.runtimeErrorNotification]
        observers = names.map { name in
            center.addObserver(forName: name, object: engine.session, queue: .main) { [weak self] notification in
                let reason = Self.describe(notification)
                print("[CosmoPix] \(reason)")
                Task { @MainActor in
                    await self?.stop(reason: reason, thermalState: ProcessInfo.processInfo.thermalState.label)
                }
            }
        }
    }

    /// Motivo detallado (con código) para poder diagnosticar cortes en pruebas reales.
    nonisolated private static func describe(_ notification: Notification) -> String {
        if notification.name == AVCaptureSession.runtimeErrorNotification {
            guard let error = notification.userInfo?[AVCaptureSessionErrorKey] as? NSError else {
                return "Error de la cámara (sin detalle)"
            }
            return "Error de la cámara (código \(error.code): \(error.localizedDescription))"
        }
        let raw = notification.userInfo?[AVCaptureSessionInterruptionReasonKey] as? Int
        let reason = raw.flatMap(AVCaptureSession.InterruptionReason.init(rawValue:))
        let text: String = switch reason {
        case .videoDeviceNotAvailableInBackground: "la app pasó a segundo plano o se bloqueó la pantalla"
        case .audioDeviceInUseByAnotherClient, .videoDeviceInUseByAnotherClient: "otra app está usando la cámara"
        case .videoDeviceNotAvailableWithMultipleForegroundApps: "varias apps en pantalla"
        case .videoDeviceNotAvailableDueToSystemPressure: "presión del sistema (temperatura o energía)"
        default: "motivo \(raw.map(String.init) ?? "desconocido")"
        }
        return "Interrumpida por el sistema: \(text)"
    }

    private func removeObservers() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers = []
    }
}

extension ProcessInfo.ThermalState {
    var label: String {
        switch self {
        case .nominal: "Normal"
        case .fair: "Templado"
        case .serious: "Caliente"
        case .critical: "Crítico"
        @unknown default: "Desconocido"
        }
    }
}
