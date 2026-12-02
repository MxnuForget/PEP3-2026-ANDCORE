//
//  EventStore.swift
//  CosmoPix — Módulo 2: Particle Detection
//
//  Lectura y escritura de events.csv (un evento por fila), legible desde Python/pandas.
//

import Foundation

nonisolated enum EventStore {
    static let header = "event_id,frame_index,t_seconds,x,y,n_pixels,width,height,peak,integral,elongation,kind,crop_file,frame_file,peak_pixel\n"

    static func url(in directory: URL) -> URL { directory.appending(path: "events.csv") }

    static func write(_ events: [CandidateEvent], to directory: URL) throws {
        var text = header
        for e in events {
            text += [
                String(e.id), String(e.frameIndex), String(format: "%.4f", e.t),
                String(format: "%.2f", e.x), String(format: "%.2f", e.y),
                String(e.pixelCount), String(e.width), String(e.height), String(e.peak),
                String(format: "%.1f", e.integral), String(format: "%.3f", e.elongation),
                e.kind.rawValue, e.cropFile, e.frameFile, String(e.peakPixel),
            ].joined(separator: ",") + "\n"
        }
        try text.write(to: url(in: directory), atomically: true, encoding: .utf8)
    }

    static func read(from directory: URL) -> [CandidateEvent] {
        guard let text = try? String(contentsOf: url(in: directory), encoding: .utf8) else { return [] }
        return text.split(separator: "\n").dropFirst().compactMap { line in
            let c = line.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
            guard c.count >= 15,
                  let id = Int(c[0]), let frame = Int(c[1]), let t = Double(c[2]),
                  let x = Double(c[3]), let y = Double(c[4]), let n = Int(c[5]),
                  let w = Int(c[6]), let h = Int(c[7]), let peak = Int(c[8]),
                  let integral = Double(c[9]), let elong = Double(c[10]),
                  let kind = CandidateEvent.Kind(rawValue: c[11]), let peakPixel = Int(c[14])
            else { return nil }
            return CandidateEvent(id: id, frameIndex: frame, t: t, x: x, y: y, pixelCount: n,
                                  width: w, height: h, peak: peak, integral: integral, elongation: elong,
                                  kind: kind, cropFile: c[12], frameFile: c[13], peakPixel: peakPixel)
        }
    }
}
