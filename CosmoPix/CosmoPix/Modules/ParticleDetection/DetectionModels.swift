//
//  DetectionModels.swift
//  CosmoPix — Módulo 2: Particle Detection
//
//  Parámetros del detector, eventos candidatos y mapa persistente de píxeles calientes.
//
//  Calibración inicial (sesión real del 2 de diciembre de 2026, 0.5 s, ISO 12 500):
//  fondo con media 0.24 y σ 0.52, pero con colas largas (≈ 4 800 píxeles ≥ 5 por frame),
//  así que media + k·σ no basta. Con un umbral absoluto ≥ 25 y excluyendo los 278 píxeles
//  calientes, no quedó ningún grupo de ruido en la muestra de 60 frames.
//

import Foundation

nonisolated struct DetectionParameters: Codable, Hashable, Sendable {
    /// Valor mínimo del píxel más brillante de un evento (0–255).
    var absoluteThreshold: Double = 30
    /// También debe superar media + k·σ del frame (protege si el fondo sube).
    var sigmaK: Double = 5
    /// Tamaño mínimo del grupo en píxeles.
    var minClusterPixels: Int = 1
    /// Los vecinos se suman al grupo si superan esta fracción del umbral.
    var growFraction: Double = 0.4
    /// Nivel desde el que un píxel cuenta para el mapa de píxeles calientes.
    var hotPixelLevel: Int = 10
    /// Un píxel es caliente si supera hotPixelLevel en al menos este número de frames de la sesión.
    var hotPixelMinFrames: Int = 3
    /// Si un frame tiene más semillas que esto, se considera ruidoso y no se analiza.
    var maxSeedsPerFrame: Int = 200
    /// Frames con luminancia media mayor se descartan (posible entrada de luz).
    var lightLeakMean: Double = 25
    /// Guardar el frame completo cuando hay un candidato.
    var saveCandidateFrames: Bool = true
}

nonisolated struct CandidateEvent: Codable, Hashable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable {
        case point = "puntual"
        case track = "traza"
        case hotPixel = "pixel_caliente"

        var label: String {
            switch self {
            case .point: "Candidato puntual"
            case .track: "Candidato con traza"
            case .hotPixel: "Píxel caliente (descartado)"
            }
        }
    }

    let id: Int
    let frameIndex: Int
    let t: Double
    /// Centroide ponderado por intensidad (píxeles).
    let x: Double
    let y: Double
    let pixelCount: Int
    let width: Int
    let height: Int
    let peak: Int
    /// Suma de (valor − media del frame) de los píxeles del grupo.
    let integral: Double
    /// √(λ₁/λ₂) de los momentos de segundo orden: 1 = redondo, grande = alargado.
    let elongation: Double
    var kind: Kind
    let cropFile: String
    let frameFile: String
    /// Índice (y·ancho + x) del píxel más brillante; sirve para reclasificar píxeles calientes.
    let peakPixel: Int
}

nonisolated struct DetectionSummary: Codable, Hashable, Sendable {
    var parameters: DetectionParameters
    var framesAnalyzed: Int
    var framesSkipped: Int
    var candidateCount: Int
    var trackCount: Int
    var hotPixelEventCount: Int
    var hotPixelCount: Int
    /// Tiempo efectivo de exposición analizado (s) = frames analizados × exposición.
    var exposedSeconds: Double

    /// Tasa de candidatos por minuto de exposición efectiva.
    var ratePerMinute: Double { exposedSeconds > 0 ? Double(candidateCount) / exposedSeconds * 60 : 0 }
}

/// Píxeles calientes acumulados entre sesiones (son una propiedad del sensor).
nonisolated struct HotPixelMap: Codable, Sendable {
    var width: Int
    var height: Int
    var pixels: Set<Int>
    var sessions: Int
    var updated: Date

    static var url: URL {
        URL.documentsDirectory.appending(path: "Calibration/hotpixels.json")
    }

    static func load(width: Int, height: Int) -> HotPixelMap {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: url),
           let map = try? decoder.decode(HotPixelMap.self, from: data),
           map.width == width, map.height == height {
            return map
        }
        return HotPixelMap(width: width, height: height, pixels: [], sessions: 0, updated: Date())
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        try? FileManager.default.createDirectory(at: Self.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? encoder.encode(self).write(to: Self.url, options: .atomic)
    }
}
