//
//  SessionRecorder.swift
//  CosmoPix — Módulo 4: ANDCORE Data
//
//  Recibe cada frame de la cámara (en la cola de frames) y:
//  1. Calcula la luminancia media y máxima del plano Y con Accelerate (vDSP).
//  2. Lee de los metadatos EXIF del frame la exposición e ISO REALES aplicados
//     (para verificar que la cámara respetó la configuración manual).
//  3. Escribe una fila en frames.csv.
//  4. Guarda 1 de cada N frames como PNG de 8 bits sin pérdida (en otra cola,
//     para no retrasar la captura).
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
}

nonisolated struct RecorderSummary: Sendable {
    let frameCount: Int
    let savedCount: Int
    let meanLuminance: Double
    let maxLuminance: Double
}

nonisolated final class SessionRecorder: @unchecked Sendable {
    static let csvHeader = "frame_index,t_seconds,exposure_s,iso,mean_luma,max_luma,saved_file\n"

    let directory: URL
    private let framesDirectory: URL
    private let csv: FileHandle
    private let saveEvery: Int
    private let writeQueue = DispatchQueue(label: "cosmopix.recorder.write", qos: .utility)

    // Estado mutable: solo se toca desde la cola de frames.
    private var rowBuffer: [Float] = []
    private var firstTimestamp: Double?
    private var frameCount = 0
    private var savedCount = 0
    private var meanSum = 0.0
    private var maxLuma: Float = 0

    init(directory: URL, saveEvery: Int) throws {
        self.directory = directory
        self.framesDirectory = directory.appending(path: "frames", directoryHint: .isDirectory)
        self.saveEvery = max(1, saveEvery)

        let fm = FileManager.default
        try fm.createDirectory(at: framesDirectory, withIntermediateDirectories: true)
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
        var sum = 0.0
        var frameMax: Float = 0
        let n = vDSP_Length(width)
        for y in 0..<height {
            let row = base + y * bytesPerRow
            var rowSum: Float = 0
            var rowMax: Float = 0
            rowBuffer.withUnsafeMutableBufferPointer { buf in
                vDSP_vfltu8(row, 1, buf.baseAddress!, 1, n)
                vDSP_sve(buf.baseAddress!, 1, &rowSum, n)
                vDSP_maxv(buf.baseAddress!, 1, &rowMax, n)
            }
            sum += Double(rowSum)
            frameMax = max(frameMax, rowMax)
        }
        let mean = Float(sum / Double(width * height))

        let index = frameCount
        frameCount += 1
        meanSum += Double(mean)
        maxLuma = max(maxLuma, frameMax)

        // Exposición e ISO reales reportados por la cámara para este frame.
        var exposure: Double?
        var iso: Double?
        if let exif = CMGetAttachment(sampleBuffer, key: kCGImagePropertyExifDictionary, attachmentModeOut: nil) as? [String: Any] {
            exposure = (exif[kCGImagePropertyExifExposureTime as String] as? NSNumber)?.doubleValue
            iso = (exif[kCGImagePropertyExifISOSpeedRatings as String] as? [NSNumber])?.first?.doubleValue
        }

        var savedName = ""
        if index % saveEvery == 0 {
            savedName = String(format: "frame_%06d.png", index)
            let data = Data(bytes: base, count: bytesPerRow * height)
            let url = framesDirectory.appending(path: savedName)
            savedCount += 1
            writeQueue.async {
                Self.writeGrayPNG(data: data, width: width, height: height, bytesPerRow: bytesPerRow, to: url)
            }
        }

        let line = [
            String(index),
            String(format: "%.4f", t),
            exposure.map { String(format: "%.6f", $0) } ?? "",
            iso.map { String(format: "%.0f", $0) } ?? "",
            String(format: "%.3f", mean),
            String(format: "%.0f", frameMax),
            savedName,
        ].joined(separator: ",") + "\n"
        try? csv.write(contentsOf: Data(line.utf8))

        return FrameStats(index: index, mean: mean, max: frameMax,
                          exposureSeconds: exposure, iso: iso, saved: !savedName.isEmpty)
    }

    /// Llamar después de detener la cámara: espera las escrituras pendientes y cierra el CSV.
    func finish() async -> RecorderSummary {
        await withCheckedContinuation { continuation in
            writeQueue.async {
                try? self.csv.close()
                continuation.resume(returning: RecorderSummary(
                    frameCount: self.frameCount,
                    savedCount: self.savedCount,
                    meanLuminance: self.frameCount > 0 ? self.meanSum / Double(self.frameCount) : 0,
                    maxLuminance: Double(self.maxLuma)
                ))
            }
        }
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
