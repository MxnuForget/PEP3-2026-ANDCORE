//
//  CaptureEngine.swift
//  CosmoPix — Módulo 1: Sensor Capture
//
//  Sesión AVFoundation configurada para dark frames:
//  - Cámara trasera principal (gran angular).
//  - Formato YUV 4:2:0 full range: el plano Y (luminancia, 8 bits) es el que se analiza.
//  - Se elige el formato con mayor exposición máxima y, a igualdad, mayor resolución.
//  - Exposición e ISO en modo manual (custom); foco y balance de blancos bloqueados.
//  - Estabilización, HDR y low-light boost desactivados cuando el hardware lo permite,
//    para reducir el procesamiento que el ISP aplica sobre los píxeles.
//
//  LIMITACIÓN: aun así los frames pasan por el ISP (p. ej. reducción de ruido).
//  No es acceso RAW al sensor. Ver docs/ARQUITECTURA.md.
//

import AVFoundation
import CoreMedia

nonisolated struct CaptureConfiguration: Sendable {
    enum ISOMode: String, CaseIterable, Sendable {
        case maximum, medium, minimum
    }

    var exposureSeconds: Double
    var isoMode: ISOMode
    var saveEveryNthFrame: Int
    /// 0 = sin límite.
    var maxDurationMinutes: Int
}

nonisolated final class CaptureEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    enum EngineError: LocalizedError {
        case noCamera, cannotAddInput, cannotAddOutput, noSuitableFormat

        var errorDescription: String? {
            switch self {
            case .noCamera: "No hay cámara trasera disponible (el simulador no tiene cámaras)."
            case .cannotAddInput: "No se pudo conectar la cámara a la sesión."
            case .cannotAddOutput: "No se pudo crear la salida de video."
            case .noSuitableFormat: "La cámara no ofrece un formato YUV compatible."
            }
        }
    }

    typealias FrameHandler = @Sendable (CMSampleBuffer) -> Void
    typealias DropHandler = @Sendable () -> Void

    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "cosmopix.capture.session")
    private let frameQueue = DispatchQueue(label: "cosmopix.capture.frames", qos: .userInitiated)
    private let output = AVCaptureVideoDataOutput()

    // Solo se leen y escriben en frameQueue.
    private var onFrame: FrameHandler?
    private var onDrop: DropHandler?

    /// Configura la cámara y arranca la sesión. Devuelve lo que realmente quedó aplicado.
    func start(config: CaptureConfiguration,
               onFrame: @escaping FrameHandler,
               onDrop: @escaping DropHandler) async throws -> AppliedCaptureSettings {
        try await withCheckedThrowingContinuation { continuation in
            sessionQueue.async {
                do {
                    let applied = try self.configure(config)
                    self.frameQueue.sync {
                        self.onFrame = onFrame
                        self.onDrop = onDrop
                    }
                    self.session.startRunning()
                    continuation.resume(returning: applied)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// Detiene la sesión y espera a que termine de procesarse el último frame.
    func stop() async {
        await withCheckedContinuation { continuation in
            sessionQueue.async {
                self.session.stopRunning()
                self.frameQueue.sync {
                    self.onFrame = nil
                    self.onDrop = nil
                }
                continuation.resume()
            }
        }
    }

    // MARK: - Configuración

    private func configure(_ config: CaptureConfiguration) throws -> AppliedCaptureSettings {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            throw EngineError.noCamera
        }

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .inputPriority   // respeta el activeFormat elegido
        session.inputs.forEach { session.removeInput($0) }
        session.outputs.forEach { session.removeOutput($0) }

        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input) else { throw EngineError.cannotAddInput }
        session.addInput(input)

        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        ]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: frameQueue)
        guard session.canAddOutput(output) else { throw EngineError.cannotAddOutput }
        session.addOutput(output)

        var stabilizationOff = true
        if let connection = output.connection(with: .video), connection.isVideoStabilizationSupported {
            connection.preferredVideoStabilizationMode = .off
            stabilizationOff = connection.preferredVideoStabilizationMode == .off
        }

        guard let format = Self.bestFormat(for: device) else { throw EngineError.noSuitableFormat }

        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }

        device.activeFormat = format

        // Duración de frame: lo más larga posible dentro del rango soportado,
        // porque la exposición no puede superar la duración del frame.
        let range = format.videoSupportedFrameRateRanges.max { $0.maxFrameDuration.seconds < $1.maxFrameDuration.seconds }
        let minFrame = range?.minFrameDuration.seconds ?? 1.0 / 30
        let maxFrame = range?.maxFrameDuration.seconds ?? 1.0 / 30
        let frameSeconds = min(max(config.exposureSeconds, minFrame), maxFrame)
        let frameDuration = range.map { frameSeconds >= maxFrame ? $0.maxFrameDuration : CMTime(seconds: frameSeconds, preferredTimescale: 1_000_000) }
            ?? CMTime(value: 1, timescale: 30)
        device.activeVideoMinFrameDuration = frameDuration
        device.activeVideoMaxFrameDuration = frameDuration

        let exposureSeconds = min(max(config.exposureSeconds, format.minExposureDuration.seconds),
                                  format.maxExposureDuration.seconds,
                                  frameDuration.seconds)
        let exposure = exposureSeconds >= format.maxExposureDuration.seconds
            ? format.maxExposureDuration
            : CMTime(seconds: exposureSeconds, preferredTimescale: 1_000_000)

        let iso: Float = switch config.isoMode {
        case .maximum: format.maxISO
        case .medium: (format.minISO + format.maxISO) / 2
        case .minimum: format.minISO
        }

        var focusLocked = false
        if device.isFocusModeSupported(.locked) {
            device.focusMode = .locked
            focusLocked = true
        }
        var whiteBalanceLocked = false
        if device.isWhiteBalanceModeSupported(.locked) {
            device.whiteBalanceMode = .locked
            whiteBalanceLocked = true
        }
        if device.isLowLightBoostSupported {
            device.automaticallyEnablesLowLightBoostWhenAvailable = false
        }
        var hdrOff = true
        if format.isVideoHDRSupported {
            device.automaticallyAdjustsVideoHDREnabled = false
            device.isVideoHDREnabled = false
            hdrOff = !device.isVideoHDREnabled
        }
        if device.isExposureModeSupported(.custom) {
            device.setExposureModeCustom(duration: exposure, iso: iso, completionHandler: nil)
        }

        let dims = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        return AppliedCaptureSettings(
            cameraName: device.localizedName,
            width: Int(dims.width),
            height: Int(dims.height),
            pixelFormat: "420f (YUV 4:2:0 full range, plano Y 8 bits)",
            exposureSeconds: exposure.seconds,
            iso: iso,
            frameDurationSeconds: frameDuration.seconds,
            focusLocked: focusLocked,
            whiteBalanceLocked: whiteBalanceLocked,
            stabilizationOff: stabilizationOff,
            lowLightBoostOff: !device.automaticallyEnablesLowLightBoostWhenAvailable,
            hdrOff: hdrOff
        )
    }

    /// Formato 420f con mayor exposición máxima; a igualdad, el de mayor resolución.
    static func bestFormat(for device: AVCaptureDevice) -> AVCaptureDevice.Format? {
        device.formats
            .filter { CMFormatDescriptionGetMediaSubType($0.formatDescription) == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange }
            .max { a, b in
                let ea = a.maxExposureDuration.seconds, eb = b.maxExposureDuration.seconds
                if ea != eb { return ea < eb }
                let da = CMVideoFormatDescriptionGetDimensions(a.formatDescription)
                let db = CMVideoFormatDescriptionGetDimensions(b.formatDescription)
                return Int(da.width) * Int(da.height) < Int(db.width) * Int(db.height)
            }
    }

    // MARK: - AVCaptureVideoDataOutputSampleBufferDelegate (en frameQueue)

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        onFrame?(sampleBuffer)
    }

    func captureOutput(_ output: AVCaptureOutput, didDrop sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        onDrop?()
    }
}
