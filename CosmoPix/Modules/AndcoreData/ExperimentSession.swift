//
//  ExperimentSession.swift
//  CosmoPix — Módulo 4: ANDCORE Data
//
//  Metadatos de una sesión experimental. Se guardan como session.json
//  dentro de la carpeta de la sesión, junto a frames.csv y frames/*.png.
//

import Foundation

/// Parámetros que realmente quedaron aplicados en la cámara (no los solicitados).
nonisolated struct AppliedCaptureSettings: Codable, Hashable, Sendable {
    let cameraName: String
    let width: Int
    let height: Int
    let pixelFormat: String
    let exposureSeconds: Double
    let iso: Float
    let frameDurationSeconds: Double
    let focusLocked: Bool
    let whiteBalanceLocked: Bool
    let stabilizationOff: Bool
    let lowLightBoostOff: Bool
    let hdrOff: Bool
}

nonisolated struct ExperimentSession: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let directoryName: String
    let startDate: Date
    var endDate: Date?
    var endReason: String?

    let appVersion: String
    let deviceModel: String
    let systemVersion: String

    let requestedExposureSeconds: Double
    let settings: AppliedCaptureSettings
    let saveEveryNthFrame: Int

    var frameCount: Int = 0
    var droppedFrameCount: Int = 0
    var savedFrameCount: Int = 0
    /// Promedio de la luminancia media de cada frame (0–255).
    var meanLuminance: Double = 0
    /// Luminancia máxima observada en toda la sesión (0–255).
    var maxLuminance: Double = 0

    /// Resultado del detector (nil en sesiones grabadas antes de la Prioridad 3).
    var detection: DetectionSummary?

    let thermalStateStart: String
    var thermalStateEnd: String?

    var duration: TimeInterval? { endDate.map { $0.timeIntervalSince(startDate) } }
    var isComplete: Bool { endDate != nil }
}

nonisolated enum DeviceInfo {
    /// Identificador del modelo, p. ej. "iPhone16,2" (iPhone 15 Pro Max).
    static var machineIdentifier: String {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}
