//
//  AppSettings.swift
//  CosmoPix
//
//  Claves y valores por defecto de la configuración persistente
//  (UserDefaults vía @AppStorage).
//

import Foundation

enum AppSettings {
    enum Key {
        /// Umbral de detección: un píxel es "brillante" si supera media + k·σ del fondo.
        static let sigmaThreshold = "detection.sigmaThreshold"
        /// Valor mínimo (0–255) del píxel más brillante de un candidato.
        static let absoluteThreshold = "detection.absoluteThreshold"
        /// Tamaño mínimo (en píxeles) de una agrupación para contarla como candidato.
        static let minClusterPixels = "detection.minClusterPixels.v2"
        /// Guardar el frame completo de cada candidato (ocupa más espacio).
        static let saveCandidateFrames = "data.saveCandidateFrames"

        /// Exposición solicitada por frame (s). Se limita al máximo que permita el formato.
        static let exposureSeconds = "capture.exposureSeconds.v2"
        /// Ganancia: máximo, medio o mínimo del rango del formato.
        static let isoMode = "capture.isoMode"
        /// Guardar 1 de cada N frames como PNG.
        static let saveEveryNthFrame = "capture.saveEveryNthFrame"
        /// Duración máxima de la sesión en minutos (0 = sin límite).
        static let maxDurationMinutes = "capture.maxDurationMinutes"
    }

    enum Default {
        static let sigmaThreshold = 5.0
        static let absoluteThreshold = 30.0
        static let minClusterPixels = 1
        static let saveCandidateFrames = true

        static let exposureSeconds = 0.5
        static let isoMode = CaptureConfiguration.ISOMode.maximum.rawValue
        static let saveEveryNthFrame = 10
        static let maxDurationMinutes = 0
    }

    /// Parámetros del detector según los ajustes guardados.
    static func detectionParameters(_ defaults: UserDefaults = .standard) -> DetectionParameters {
        var p = DetectionParameters()
        p.sigmaK = defaults.object(forKey: Key.sigmaThreshold) as? Double ?? Default.sigmaThreshold
        p.absoluteThreshold = defaults.object(forKey: Key.absoluteThreshold) as? Double ?? Default.absoluteThreshold
        p.minClusterPixels = defaults.object(forKey: Key.minClusterPixels) as? Int ?? Default.minClusterPixels
        p.saveCandidateFrames = defaults.object(forKey: Key.saveCandidateFrames) as? Bool ?? Default.saveCandidateFrames
        return p
    }
}
