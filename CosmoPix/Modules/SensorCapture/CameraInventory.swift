//
//  CameraInventory.swift
//  CosmoPix — Módulo 1: Sensor Capture
//
//  Descubre las cámaras físicas y lee sus límites reales (ISO, exposición,
//  resolución). Sirve para "investigar los parámetros disponibles" con datos
//  del propio dispositivo en lugar de suponerlos.
//

import AVFoundation
import CoreMedia

struct CameraInfo: Identifiable, Hashable {
    let id: String              // AVCaptureDevice.uniqueID
    let name: String
    let position: String
    let minISO: Float
    let maxISO: Float
    /// Exposición máxima (s) del formato activo.
    let activeMaxExposure: Double
    /// Exposición máxima (s) entre todos los formatos del dispositivo.
    let bestMaxExposure: Double
    let minExposure: Double
    let supportsCustomExposure: Bool
    let supportsFocusLock: Bool
    let formatCount: Int
    /// Mayor resolución de video entre los formatos (ancho × alto).
    let maxVideoDimensions: CMVideoDimensions
    /// Mayor resolución de foto entre los formatos (p. ej. 48 MP en la principal).
    let maxPhotoDimensions: CMVideoDimensions
}

extension CMVideoDimensions: @retroactive Hashable, @retroactive Equatable {
    public static func == (a: CMVideoDimensions, b: CMVideoDimensions) -> Bool {
        a.width == b.width && a.height == b.height
    }
    public func hash(into h: inout Hasher) { h.combine(width); h.combine(height) }

    var megapixels: Double { Double(width) * Double(height) / 1_000_000 }
    var label: String { "\(width)×\(height)" }
}

enum CameraInventory {
    /// Cámaras traseras y frontal individuales (no las virtuales "dual/triple").
    static func discover() -> [CameraInfo] {
        let session = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .builtInUltraWideCamera, .builtInTelephotoCamera],
            mediaType: .video,
            position: .unspecified
        )
        return session.devices.map { describe($0) }
    }

    static func describe(_ device: AVCaptureDevice) -> CameraInfo {
        let active = device.activeFormat
        var bestExposure = 0.0
        var maxVideo = CMVideoDimensions(width: 0, height: 0)
        var maxPhoto = CMVideoDimensions(width: 0, height: 0)

        for format in device.formats {
            bestExposure = max(bestExposure, format.maxExposureDuration.seconds)
            let dims = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            if dims.megapixels > maxVideo.megapixels { maxVideo = dims }
            for photo in format.supportedMaxPhotoDimensions where photo.megapixels > maxPhoto.megapixels {
                maxPhoto = photo
            }
        }

        return CameraInfo(
            id: device.uniqueID,
            name: device.localizedName,
            position: positionLabel(device.position),
            minISO: active.minISO,
            maxISO: active.maxISO,
            activeMaxExposure: active.maxExposureDuration.seconds,
            bestMaxExposure: bestExposure,
            minExposure: active.minExposureDuration.seconds,
            supportsCustomExposure: device.isExposureModeSupported(.custom),
            supportsFocusLock: device.isFocusModeSupported(.locked),
            formatCount: device.formats.count,
            maxVideoDimensions: maxVideo,
            maxPhotoDimensions: maxPhoto
        )
    }

    private static func positionLabel(_ p: AVCaptureDevice.Position) -> String {
        switch p {
        case .back: "Trasera"
        case .front: "Frontal"
        default: "—"
        }
    }
}

extension Double {
    /// Duración legible: "1/30 s" para fracciones, "1.0 s" para ≥ 1 s.
    var exposureLabel: String {
        guard self > 0, isFinite else { return "—" }
        if self >= 1 { return String(format: "%.1f s", self) }
        return "1/\(Int((1 / self).rounded())) s"
    }
}
