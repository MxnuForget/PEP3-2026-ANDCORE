//
//  SessionAnalysis.swift
//  CosmoPix — Módulo 3: Event Analysis
//
//  Lee frames.csv y events.csv de una sesión y calcula:
//  - tasa de candidatos por minuto de exposición efectiva, con IC 95 % exacto de Poisson;
//  - conteos por intervalo de tiempo (solo intervalos completos) y su comparación con Poisson;
//  - distribuciones de pico, tamaño y alargamiento de los candidatos;
//  - evolución del fondo (media y σ por frame).
//
//  Solo cuentan los frames analizados por el detector y los eventos que NO son píxeles calientes.
//

import Foundation

nonisolated struct SessionAnalysis: Sendable {
    struct Bin: Identifiable, Sendable {
        let index: Int
        let startMinute: Double
        let exposedSeconds: Double
        let count: Int
        var id: Int { index }
    }

    struct FramePoint: Identifiable, Sendable {
        let t: Double
        let mean: Double
        let sigma: Double
        let max: Double
        var id: Double { t }
    }

    struct Rate: Sendable {
        let count: Int
        let exposedSeconds: Double
        var perMinute: Double { exposedSeconds > 0 ? Double(count) / exposedSeconds * 60 : 0 }
        /// IC 95 % exacto (Garwood) de la tasa por minuto.
        var interval: (lower: Double, upper: Double) {
            guard exposedSeconds > 0 else { return (0, 0) }
            let ci = PoissonStatistics.confidenceInterval(count: count)
            let minutes = exposedSeconds / 60
            return (ci.lower / minutes, ci.upper / minutes)
        }
    }

    let session: ExperimentSession
    let binSeconds: Double
    let rate: Rate
    let candidates: [CandidateEvent]
    let hotPixelEvents: Int
    let bins: [Bin]
    let incompleteBins: Int
    let frames: [FramePoint]
    let dispersion: PoissonStatistics.DispersionTest?
    let goodnessOfFit: PoissonStatistics.GoodnessOfFit?

    var binCounts: [Int] { bins.map(\.count) }

    /// Frecuencia observada de cada conteo por intervalo frente a la esperada por Poisson(λ̂).
    var countDistribution: [(k: Int, observed: Int, expected: Double)] {
        let counts = binCounts
        guard !counts.isEmpty else { return [] }
        let lambda = Double(counts.reduce(0, +)) / Double(counts.count)
        let upper = max(counts.max() ?? 0, Int((lambda + 3 * lambda.squareRoot()).rounded(.up)), 2)
        return (0...upper).map { k in
            (k, counts.filter { $0 == k }.count, Double(counts.count) * PoissonStatistics.pmf(k, lambda: lambda))
        }
    }

    /// nil si la sesión es anterior al detector (sin columna "analyzed").
    static func load(_ session: ExperimentSession, binSeconds: Double = 60) -> SessionAnalysis? {
        guard session.detection != nil else { return nil }
        let directory = SessionStore.directory(for: session)
        guard let text = try? String(contentsOf: directory.appending(path: "frames.csv"), encoding: .utf8) else { return nil }

        var lines = text.split(separator: "\n")
        guard !lines.isEmpty else { return nil }
        let header = lines.removeFirst().split(separator: ",").map(String.init)
        func column(_ name: String) -> Int? { header.firstIndex(of: name) }
        guard let iT = column("t_seconds"), let iMean = column("mean_luma"), let iMax = column("max_luma"),
              let iAnalyzed = column("analyzed"), let iIndex = column("frame_index") else { return nil }
        let iSigma = column("sigma_luma")
        let iExposure = column("exposure_s")
        let fallbackExposure = session.settings.exposureSeconds

        var frames: [FramePoint] = []
        var frameTime: [Int: Double] = [:]
        var binExposure: [Int: Double] = [:]
        var binFrames: [Int: Int] = [:]
        for line in lines {
            let c = line.split(separator: ",", omittingEmptySubsequences: false)
            guard c.count == header.count, let t = Double(c[iT]), let index = Int(c[iIndex]) else { continue }
            frameTime[index] = t
            guard c[iAnalyzed] == "1" else { continue }
            let exposure = iExposure.flatMap { Double(c[$0]) } ?? fallbackExposure
            let bin = Int(t / binSeconds)
            binExposure[bin, default: 0] += exposure
            binFrames[bin, default: 0] += 1
            frames.append(FramePoint(t: t, mean: Double(c[iMean]) ?? 0,
                                     sigma: iSigma.flatMap { Double(c[$0]) } ?? 0,
                                     max: Double(c[iMax]) ?? 0))
        }

        let events = EventStore.read(from: directory)
        let candidates = events.filter { $0.kind != .hotPixel }

        // Un intervalo es "completo" si tiene al menos el 90 % de los frames analizados del intervalo más lleno.
        let fullFrames = binFrames.values.max() ?? 0
        let fullBins = binFrames.filter { Double($0.value) >= 0.9 * Double(fullFrames) }.keys.sorted()
        let bins = fullBins.map { b in
            Bin(index: b, startMinute: Double(b) * binSeconds / 60, exposedSeconds: binExposure[b] ?? 0,
                count: candidates.filter { Int((frameTime[$0.frameIndex] ?? $0.t) / binSeconds) == b }.count)
        }
        let counts = bins.map(\.count)

        return SessionAnalysis(
            session: session,
            binSeconds: binSeconds,
            rate: Rate(count: candidates.count, exposedSeconds: binExposure.values.reduce(0, +)),
            candidates: candidates,
            hotPixelEvents: session.detection?.hotPixelEventCount ?? 0,
            bins: bins,
            incompleteBins: binFrames.count - bins.count,
            frames: downsample(frames, to: 600),
            dispersion: PoissonStatistics.dispersionTest(counts),
            goodnessOfFit: PoissonStatistics.goodnessOfFit(counts)
        )
    }

    /// Para graficar: como mucho `limit` puntos, conservando el máximo de cada grupo.
    private static func downsample(_ points: [FramePoint], to limit: Int) -> [FramePoint] {
        guard points.count > limit else { return points }
        let step = Int((Double(points.count) / Double(limit)).rounded(.up))
        return stride(from: 0, to: points.count, by: step).map { start in
            let chunk = points[start..<min(start + step, points.count)]
            let n = Double(chunk.count)
            return FramePoint(t: chunk.first!.t,
                              mean: chunk.reduce(0) { $0 + $1.mean } / n,
                              sigma: chunk.reduce(0) { $0 + $1.sigma } / n,
                              max: chunk.map(\.max).max() ?? 0)
        }
    }
}
