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

    var isRunning: Bool { phase == .running }
    var isBusy: Bool { phase == .starting || phase == .stopping }
    var elapsed: TimeInterval { current.map { now.timeIntervalSince($0.startDate) } ?? 0 }
    var lightLeakSuspected: Bool { isRunning && frames > 0 && lastMean > Self.lightLeakThreshold }

    private let engine = CaptureEngine()
    private var recorder: SessionRecorder?
    private weak var store: SessionStore?
    private var ticker: Task<Void, Never>?
    private var maxDuration: TimeInterval = 0
    private var observers: [any NSObjectProtocol] = []

    func start(config: CaptureConfiguration, thermalState: String, store: SessionStore) async {
        switch phase {
        case .idle, .failed: break
        default: return
        }
        phase = .starting
        self.store = store
        frames = 0; dropped = 0; saved = 0
        lastMean = 0; lastMax = 0; lastExposure = nil; lastISO = nil

        let startDate = Date()
        let directoryName = SessionStore.makeDirectoryName(for: startDate)
        let directory = SessionStore.rootURL.appending(path: directoryName, directoryHint: .isDirectory)

        do {
            let recorder = try SessionRecorder(directory: directory, saveEvery: config.saveEveryNthFrame)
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
        let names: [(Notification.Name, String)] = [
            (AVCaptureSession.wasInterruptedNotification, "Interrumpida por el sistema (app en segundo plano, llamada u otra app usando la cámara)"),
            (AVCaptureSession.runtimeErrorNotification, "Error de la cámara durante la captura"),
        ]
        observers = names.map { name, reason in
            center.addObserver(forName: name, object: engine.session, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    await self?.stop(reason: reason, thermalState: ProcessInfo.processInfo.thermalState.label)
                }
            }
        }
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
