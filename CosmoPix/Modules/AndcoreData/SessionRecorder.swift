//
//  SessionRecorder.swift
//  CosmoPix — Módulo 4: ANDCORE Data
//
//  Recibe cada frame de la cámara (en la cola de frames) y:
//  1. Calcula media, desviación estándar y máximo por fila del plano Y con Accelerate (vDSP).
//  2. Lee del EXIF del frame la exposición e ISO REALES aplicados.
//  3. Si el frame es válido (exposición manual ya aplicada, sin entrada de luz), lo pasa
//     al detector de partículas (Módulo 2).
//  4. Escribe una fila en frames.csv.
//  5. Cada ~0.5 s arma una miniatura para la vista en vivo (máximo de bloques de 8×8 px, brillo ×8).
//  6. Guarda como PNG de 8 bits sin pérdida: 1 de cada N frames, todos los frames con
//     candidatos y un recorte de 48×48 de cada evento (en otra cola, para no frenar la captura).
//

import Accelerate
import CoreMedia
import CoreVideo
import Foundation
import ImageIO
import UniformTypeIdentifiers

nonisolated struct FrameStats: Sendable {
    let index: Int
    let mean: Float
    let max: Float
    let exposureSeconds: Double?
    let iso: Double?
    let saved: Bool
    let analyzed: Bool
    let newCandidates: Int
    /// Miniatura para la vista en vivo (solo en algunos frames).
    let preview: LivePreview?
    /// Posición normalizada (0…1) de los eventos nuevos de este frame.
    let eventPositions: [CGPoint]
}

/// Miniatura del sensor: cada píxel es el máximo de un bloque de `block`×`block` píxeles
/// (así un impacto de 1 píxel sigue visible) con el brillo multiplicado. Solo para mostrar.
nonisolated struct LivePreview: Sendable {
    let pixels: [UInt8]
    let width: Int
    let height: Int
    let block: Int
}

nonisolated struct RecorderSummary: Sendable {
    let frameCount: Int
    let savedCount: Int
    let meanLuminance: Double
    let maxLuminance: Double
    let detection: DetectionSummary?
}

nonisolated final class SessionRecorder: @unchecked Sendable {
    static let csvHeader = "frame_index,t_seconds,exposure_s,iso,mean_luma,sigma_luma,max_luma,analyzed,candidates,saved_file\n"
    static let cropSize = 48
    static let previewBlock = 8
    static let previewGain: Float = 8
    static let previewInterval = 0.45

    let directory: URL
    private let framesDirectory: URL
    private let eventsDirectory: URL
    private let csv: FileHandle
    private let saveEvery: Int
    private let targetExposure: Double
    private let detectionParameters: DetectionParameters
    private let writeQueue = DispatchQueue(label: "cosmopix.recorder.write", qos: .utility)

    // Estado mutable: solo se toca desde la cola de frames.
    private var rowBuffer: [Float] = []
    private var rowMax: [Float] = []
    private var detector: ParticleDetector?
    private var hotMap: HotPixelMap?
    private var firstTimestamp: Double?
    private var frameCount = 0
    private var savedCount = 0
    private var meanSum = 0.0
    private var maxLuma: Float = 0
    private var lastPreviewTime = -Double.infinity
    private var bandMax: [Float] = []
    private var poolRow: [Float] = []

    /// - Parameter targetExposure: exposición manual esperada (s). Los frames cuyo EXIF difiere
    ///   más de un 5 % (los primeros, con autoexposición) no se analizan.
    init(directory: URL, saveEvery: Int, targetExposure: Double, detection: DetectionParameters) throws {
        self.directory = directory
        self.framesDirectory = directory.appending(path: "frames", directoryHint: .isDirectory)
        self.eventsDirectory = directory.appending(path: "events", directoryHint: .isDirectory)
        self.saveEvery = max(1, saveEvery)
        self.targetExposure = targetExposure
        self.detectionParameters = detection

        let fm = FileManager.default
        try fm.createDirectory(at: framesDirectory, withIntermediateDirectories: true)
        try fm.createDirectory(at: eventsDirectory, withIntermediateDirectories: true)
        let csvURL = directory.appending(path: "frames.csv")
        fm.createFile(atPath: csvURL.path(), contents: Data(Self.csvHeader.utf8))
        csv = try FileHandle(forWritingTo: csvURL)
        try csv.seekToEnd()
    }

    func process(_ sampleBuffer: CMSampleBuffer) -> FrameStats? {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return nil }

        let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        if firstTimestamp == nil { firstTimestamp = timestamp }
        let t = timestamp - (firstTimestamp ?? timestamp)

        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        let width = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
        let bytesPerRow = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
        guard width > 0, height > 0,
              let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)?.assumingMemoryBound(to: UInt8.self)
        else { return nil }

        // Estadísticas fila por fila (las filas pueden tener relleno: bytesPerRow ≥ width).
        if rowBuffer.count != width { rowBuffer = [Float](repeating: 0, count: width) }
        if rowMax.count != height { rowMax = [Float](repeating: 0, count: height) }
        var sum = 0.0
        var sumSquares = 0.0
        var frameMax: Float = 0
        let n = vDSP_Length(width)

        // Miniatura en vivo: se arma en la misma pasada, con operaciones vectoriales.
        let block = Self.previewBlock
        let outW = width / block, outH = height / block
        var previewPixels: [UInt8]?
        if timestamp - lastPreviewTime >= Self.previewInterval, outW > 0, outH > 0 {
            lastPreviewTime = timestamp
            previewPixels = [UInt8](repeating: 0, count: outW * outH)
            if bandMax.count != width { bandMax = [Float](repeating: 0, count: width) }
            if poolRow.count != outW { poolRow = [Float](repeating: 0, count: outW) }
        }

        for y in 0..<height {
            let row = base + y * bytesPerRow
            var rowSum: Float = 0
            var rowSq: Float = 0
            var rowPeak: Float = 0
            rowBuffer.withUnsafeMutableBufferPointer { buf in
                vDSP_vfltu8(row, 1, buf.baseAddress!, 1, n)
                vDSP_sve(buf.baseAddress!, 1, &rowSum, n)
                vDSP_svesq(buf.baseAddress!, 1, &rowSq, n)
                vDSP_maxv(buf.baseAddress!, 1, &rowPeak, n)
            }
            sum += Double(rowSum)
            sumSquares += Double(rowSq)
            rowMax[y] = rowPeak
            frameMax = max(frameMax, rowPeak)
            if previewPixels != nil, y / block < outH {
                accumulatePreview(row: y, block: block, outW: outW, n: n, into: &previewPixels!)
            }
        }
        let count = Double(width * height)
        let meanD = sum / count
        let sigma = max(sumSquares / count - meanD * meanD, 0).squareRoot()
        let mean = Float(meanD)

        let index = frameCount
        frameCount += 1
        meanSum += meanD
        maxLuma = max(maxLuma, frameMax)

        // Exposición e ISO reales reportados por la cámara para este frame.
        var exposure: Double?
        var iso: Double?
        if let exif = CMGetAttachment(sampleBuffer, key: kCGImagePropertyExifDictionary, attachmentModeOut: nil) as? [String: Any] {
            exposure = (exif[kCGImagePropertyExifExposureTime as String] as? NSNumber)?.doubleValue
            iso = (exif[kCGImagePropertyExifISOSpeedRatings as String] as? [NSNumber])?.first?.doubleValue
        }

        // Detección (Módulo 2).
        if detector == nil {
            let map = HotPixelMap.load(width: width, height: height)
            hotMap = map
            detector = ParticleDetector(parameters: detectionParameters, width: width, height: height, knownHot: map.pixels)
        }
        let exposureOK = exposure.map { abs($0 - targetExposure) / targetExposure <= 0.05 } ?? false
        let dark = meanD <= detectionParameters.lightLeakMean
        var newEvents: [CandidateEvent] = []
        var analyzed = false
        if let detector {
            if exposureOK && dark {
                let result = detector.analyze(base: base, bytesPerRow: bytesPerRow, rowMax: rowMax,
                                              mean: meanD, sigma: sigma, frameIndex: index, t: t)
                analyzed = !result.skipped
                newEvents = result.newEvents
            } else {
                detector.skipFrame()
            }
        }

        // Guardado de imágenes.
        var savedName = ""
        let saveFull = index % saveEvery == 0 || (!newEvents.isEmpty && detectionParameters.saveCandidateFrames)
        if saveFull {
            savedName = String(format: "frame_%06d.png", index)
            let data = Data(bytes: base, count: bytesPerRow * height)
            let url = framesDirectory.appending(path: savedName)
            savedCount += 1
            writeQueue.async {
                Self.writeGrayPNG(data: data, width: width, height: height, bytesPerRow: bytesPerRow, to: url)
            }
        }
        for event in newEvents {
            let crop = Self.crop(base: base, width: width, height: height, bytesPerRow: bytesPerRow,
                                 centerX: Int(event.x.rounded()), centerY: Int(event.y.rounded()), size: Self.cropSize)
            let url = directory.appending(path: event.cropFile)
            writeQueue.async {
                Self.writeGrayPNG(data: crop.data, width: crop.width, height: crop.height, bytesPerRow: crop.width, to: url)
            }
        }

        let line = [
            String(index),
            String(format: "%.4f", t),
            exposure.map { String(format: "%.6f", $0) } ?? "",
            iso.map { String(format: "%.0f", $0) } ?? "",
            String(format: "%.3f", mean),
            String(format: "%.3f", sigma),
            String(format: "%.0f", frameMax),
            analyzed ? "1" : "0",
            String(newEvents.count),
            savedName,
        ].joined(separator: ",") + "\n"
        try? csv.write(contentsOf: Data(line.utf8))

        return FrameStats(index: index, mean: mean, max: frameMax,
                          exposureSeconds: exposure, iso: iso, saved: !savedName.isEmpty,
                          analyzed: analyzed, newCandidates: newEvents.count,
                          preview: previewPixels.map { LivePreview(pixels: $0, width: outW, height: outH, block: block) },
                          eventPositions: newEvents.map { CGPoint(x: $0.x / Double(width), y: $0.y / Double(height)) })
    }

    /// Junta la fila actual (ya convertida a Float en rowBuffer) en el máximo de su franja;
    /// al cerrar la franja reduce cada bloque horizontal y escribe una fila de la miniatura.
    private func accumulatePreview(row y: Int, block: Int, outW: Int, n: vDSP_Length, into pixels: inout [UInt8]) {
        rowBuffer.withUnsafeBufferPointer { src in
            bandMax.withUnsafeMutableBufferPointer { band in
                if y % block == 0 {
                    band.baseAddress!.update(from: src.baseAddress!, count: src.count)
                } else {
                    vDSP_vmax(src.baseAddress!, 1, band.baseAddress!, 1, band.baseAddress!, 1, n)
                }
            }
        }
        guard y % block == block - 1 else { return }
        let count = vDSP_Length(outW)
        var gain = Self.previewGain
        var low: Float = 0, high: Float = 255
        bandMax.withUnsafeBufferPointer { band in
            poolRow.withUnsafeMutableBufferPointer { out in
                let o = out.baseAddress!
                vDSP_mmov(band.baseAddress!, o, 1, count, vDSP_Length(block), 1)
                for k in 1..<block {
                    vDSP_vmax(band.baseAddress! + k, vDSP_Stride(block), o, 1, o, 1, count)
                }
                vDSP_vsmul(o, 1, &gain, o, 1, count)
                vDSP_vclip(o, 1, &low, &high, o, 1, count)
                pixels.withUnsafeMutableBufferPointer { dst in
                    vDSP_vfixu8(o, 1, dst.baseAddress! + (y / block) * outW, 1, count)
                }
            }
        }
    }

    /// Llamar después de detener la cámara: cierra la detección, escribe events.csv,
    /// actualiza el mapa de píxeles calientes y espera las escrituras pendientes.
    func finish() async -> RecorderSummary {
        var detection: DetectionSummary?
        if let detector {
            let (summary, sessionHot) = detector.finish(exposureSeconds: targetExposure)
            detection = summary
            try? EventStore.write(detector.events, to: directory)
            if var map = hotMap {
                map.pixels.formUnion(sessionHot)
                map.sessions += 1
                map.updated = Date()
                map.save()
            }
        }
        let result = RecorderSummary(
            frameCount: frameCount,
            savedCount: savedCount,
            meanLuminance: frameCount > 0 ? meanSum / Double(frameCount) : 0,
            maxLuminance: Double(maxLuma),
            detection: detection
        )
        return await withCheckedContinuation { continuation in
            writeQueue.async {
                try? self.csv.close()
                continuation.resume(returning: result)
            }
        }
    }

    // MARK: - Imágenes

    private static func crop(base: UnsafePointer<UInt8>, width: Int, height: Int, bytesPerRow: Int,
                             centerX: Int, centerY: Int, size: Int) -> (data: Data, width: Int, height: Int) {
        let x0 = min(max(centerX - size / 2, 0), max(width - size, 0))
        let y0 = min(max(centerY - size / 2, 0), max(height - size, 0))
        let w = min(size, width), h = min(size, height)
        var data = Data(count: w * h)
        data.withUnsafeMutableBytes { out in
            for row in 0..<h {
                let src = base + (y0 + row) * bytesPerRow + x0
                out.baseAddress!.advanced(by: row * w).copyMemory(from: src, byteCount: w)
            }
        }
        return (data, w, h)
    }

    /// PNG en escala de grises de 8 bits: compresión sin pérdida, cada valor de píxel se conserva.
    private static func writeGrayPNG(data: Data, width: Int, height: Int, bytesPerRow: Int, to url: URL) {
        guard let provider = CGDataProvider(data: data as CFData),
              let image = CGImage(width: width, height: height,
                                  bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: bytesPerRow,
                                  space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false,
                                  intent: .defaultIntent),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return }
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }
}
