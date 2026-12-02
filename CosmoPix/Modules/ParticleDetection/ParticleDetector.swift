//
//  ParticleDetector.swift
//  CosmoPix — Módulo 2: Particle Detection
//
//  Detección de eventos candidatos en el plano Y (8 bits) de cada dark frame:
//
//  1. Umbral T = máx(umbral absoluto, media + k·σ del frame).
//  2. Solo se recorren las filas cuyo máximo ≥ nivel de píxel caliente (casi todas se saltan).
//  3. Cada píxel ≥ T es una semilla; el grupo crece con vecinos (8-conexión) ≥ T·fracción.
//  4. Se miden centroide, tamaño, pico, integral y alargamiento (momentos de 2º orden).
//  5. Píxeles calientes: los que superan el nivel en ≥ N frames de la sesión, más los de
//     sesiones anteriores (mapa persistente). Un grupo cuyo pico es caliente se descarta.
//     Al final de la sesión se reclasifica todo con el mapa completo.
//
//  Clasificación descriptiva (NO identifica partículas):
//  - "traza": grupo alargado (posible partícula atravesando el sensor en ángulo).
//  - "puntual": grupo compacto.
//  - "píxel caliente": defecto fijo del sensor, descartado.
//
//  Se usa solo desde la cola de frames.
//

import Foundation

nonisolated final class ParticleDetector {
    struct FrameResult {
        var newEvents: [CandidateEvent] = []
        var skipped = false
    }

    let parameters: DetectionParameters
    let width: Int
    let height: Int

    private var knownHot: Set<Int>
    private var hotCounts: [Int: Int] = [:]
    private(set) var events: [CandidateEvent] = []
    private(set) var framesAnalyzed = 0
    private(set) var framesSkipped = 0
    private var hotHitsDiscarded = 0
    private var nextID = 1

    init(parameters: DetectionParameters, width: Int, height: Int, knownHot: Set<Int>) {
        self.parameters = parameters
        self.width = width
        self.height = height
        self.knownHot = knownHot
    }

    func isHot(_ pixel: Int) -> Bool {
        knownHot.contains(pixel) || hotCounts[pixel, default: 0] >= parameters.hotPixelMinFrames
    }

    /// Marca un frame que no se analiza (autoexposición, luz, etc.).
    func skipFrame() { framesSkipped += 1 }

    /// - Parameters:
    ///   - base: primer byte del plano Y.
    ///   - rowMax: máximo de cada fila (ya calculado con vDSP).
    func analyze(base: UnsafePointer<UInt8>, bytesPerRow: Int, rowMax: [Float],
                 mean: Double, sigma: Double, frameIndex: Int, t: Double) -> FrameResult {
        var result = FrameResult()
        let threshold = max(parameters.absoluteThreshold, mean + parameters.sigmaK * sigma)
        let hotLevel = UInt8(clamping: parameters.hotPixelLevel)
        let seedLevel = UInt8(clamping: Int(threshold.rounded(.up)))

        var seeds: [Int] = []
        for y in 0..<height where rowMax[y] >= Float(hotLevel) {
            let row = base + y * bytesPerRow
            for x in 0..<width {
                let v = row[x]
                guard v >= hotLevel else { continue }
                let index = y * width + x
                hotCounts[index, default: 0] += 1
                if v >= seedLevel { seeds.append(index) }
            }
        }

        if seeds.count > parameters.maxSeedsPerFrame {
            framesSkipped += 1
            result.skipped = true
            return result
        }
        framesAnalyzed += 1

        let growLevel = UInt8(clamping: max(Int(hotLevel), Int((threshold * parameters.growFraction).rounded())))
        var visited = Set<Int>()

        for seed in seeds where !visited.contains(seed) {
            // Crecimiento de región (8-conexión), limitado a una ventana de 64×64 alrededor de la semilla.
            let sx = seed % width, sy = seed / width
            var stack = [seed]
            var pixels: [(x: Int, y: Int, v: Int)] = []
            visited.insert(seed)
            while let p = stack.popLast() {
                let px = p % width, py = p / width
                let v = Int(base[py * bytesPerRow + px])
                pixels.append((px, py, v))
                for dy in -1...1 {
                    for dx in -1...1 where dx != 0 || dy != 0 {
                        let nx = px + dx, ny = py + dy
                        guard nx >= 0, ny >= 0, nx < width, ny < height,
                              abs(nx - sx) <= 32, abs(ny - sy) <= 32 else { continue }
                        let n = ny * width + nx
                        guard !visited.contains(n), base[ny * bytesPerRow + nx] >= growLevel else { continue }
                        visited.insert(n)
                        stack.append(n)
                    }
                }
            }

            guard pixels.count >= parameters.minClusterPixels else { continue }
            let peak = pixels.max { $0.v < $1.v }!
            let peakIndex = peak.y * width + peak.x
            if isHot(peakIndex) {
                hotHitsDiscarded += 1
                continue
            }

            // Momentos ponderados por (valor − media).
            var w = 0.0, mx = 0.0, my = 0.0
            for p in pixels {
                let wi = max(Double(p.v) - mean, 0.001)
                w += wi; mx += wi * Double(p.x); my += wi * Double(p.y)
            }
            mx /= w; my /= w
            var sxx = 0.0, syy = 0.0, sxy = 0.0
            for p in pixels {
                let wi = max(Double(p.v) - mean, 0.001)
                let dx = Double(p.x) - mx, dy = Double(p.y) - my
                sxx += wi * dx * dx; syy += wi * dy * dy; sxy += wi * dx * dy
            }
            sxx /= w; syy /= w; sxy /= w
            let half = (sxx + syy) / 2
            let root = ((sxx - syy) / 2 * (sxx - syy) / 2 + sxy * sxy).squareRoot()
            let l1 = half + root, l2 = max(half - root, 1e-3)
            let elongation = pixels.count >= 3 ? (l1 / l2).squareRoot() : 1

            let xs = pixels.map(\.x), ys = pixels.map(\.y)
            let kind: CandidateEvent.Kind = (elongation >= 2.5 && pixels.count >= 5) ? .track : .point
            let id = nextID
            nextID += 1
            let event = CandidateEvent(
                id: id, frameIndex: frameIndex, t: t, x: mx, y: my,
                pixelCount: pixels.count,
                width: xs.max()! - xs.min()! + 1, height: ys.max()! - ys.min()! + 1,
                peak: peak.v, integral: w, elongation: elongation, kind: kind,
                cropFile: String(format: "events/event_%04d.png", id),
                frameFile: parameters.saveCandidateFrames ? String(format: "frames/frame_%06d.png", frameIndex) : "",
                peakPixel: peakIndex
            )
            events.append(event)
            result.newEvents.append(event)
        }
        return result
    }

    /// Reclasifica con el mapa final de píxeles calientes y devuelve el resumen.
    func finish(exposureSeconds: Double) -> (summary: DetectionSummary, sessionHot: Set<Int>) {
        let sessionHot = Set(hotCounts.filter { $0.value >= parameters.hotPixelMinFrames }.keys)
        for i in events.indices where knownHot.contains(events[i].peakPixel) || sessionHot.contains(events[i].peakPixel) {
            events[i].kind = .hotPixel
        }
        let candidates = events.filter { $0.kind != .hotPixel }
        let summary = DetectionSummary(
            parameters: parameters,
            framesAnalyzed: framesAnalyzed,
            framesSkipped: framesSkipped,
            candidateCount: candidates.count,
            trackCount: candidates.filter { $0.kind == .track }.count,
            hotPixelEventCount: hotHitsDiscarded + (events.count - candidates.count),
            hotPixelCount: sessionHot.union(knownHot).count,
            exposedSeconds: Double(framesAnalyzed) * exposureSeconds
        )
        return (summary, sessionHot)
    }
}
