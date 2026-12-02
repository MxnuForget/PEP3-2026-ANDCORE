//
//  DetectionView.swift
//  CosmoPix
//
//  Pantalla 3: eventos candidatos de cada sesión (events.csv + recortes PNG).
//  Los recortes se muestran con contraste estirado: el fondo es casi 0 y sin
//  estirar no se vería nada. Los valores numéricos son los originales.
//

import CoreGraphics
import ImageIO
import SwiftUI

struct DetectionView: View {
    @Environment(SessionStore.self) private var store
    @Environment(CaptureController.self) private var capture

    private var analyzedSessions: [ExperimentSession] {
        store.sessions.filter { $0.detection != nil }
    }

    var body: some View {
        NavigationStack {
            Group {
                if analyzedSessions.isEmpty {
                    PendingModuleView(
                        title: "Sin sesiones analizadas",
                        systemImage: "sparkles",
                        priority: capture.isRunning ? "Sesión en curso: \(capture.candidates) candidato(s)" : "Detector listo",
                        detail: "Graba una sesión de dark frames en Captura. Al terminar, sus eventos candidatos aparecerán aquí."
                    )
                } else {
                    List(analyzedSessions) { session in
                        NavigationLink(value: session) { SessionDetectionRow(session: session) }
                            .listRowBackground(Theme.panel)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .instrumentScreen()
            .navigationTitle("Detección")
            .navigationDestination(for: ExperimentSession.self) { SessionEventsView(session: $0) }
            .onAppear { store.reload() }
        }
    }
}

private struct SessionDetectionRow: View {
    let session: ExperimentSession

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(session.startDate.formatted(date: .abbreviated, time: .shortened))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
            if let d = session.detection {
                Text("\(d.candidateCount) candidatos · \(d.trackCount) con traza · \(String(format: "%.2f", d.ratePerMinute))/min")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(d.candidateCount > 0 ? Theme.accent : Theme.secondaryText)
            }
        }
    }
}

struct SessionEventsView: View {
    let session: ExperimentSession
    @State private var events: [CandidateEvent] = []
    @State private var showHot = false

    private var visible: [CandidateEvent] {
        showHot ? events : events.filter { $0.kind != .hotPixel }
    }

    var body: some View {
        List {
            if let d = session.detection {
                Section("Resumen") {
                    MetricRow(label: "Frames analizados", value: "\(d.framesAnalyzed)")
                    MetricRow(label: "Frames no analizados", value: "\(d.framesSkipped)")
                    MetricRow(label: "Exposición efectiva", value: Duration.seconds(d.exposedSeconds)
                        .formatted(.time(pattern: .hourMinuteSecond)))
                    MetricRow(label: "Eventos candidatos", value: "\(d.candidateCount)", color: Theme.accent)
                    MetricRow(label: "Con traza (alargados)", value: "\(d.trackCount)")
                    MetricRow(label: "Tasa", value: String(format: "%.2f / min", d.ratePerMinute))
                    MetricRow(label: "Descartados por píxel caliente", value: "\(d.hotPixelEventCount)")
                    MetricRow(label: "Píxeles calientes en el mapa", value: "\(d.hotPixelCount)")
                    MetricRow(label: "Umbral", value: String(format: "≥ %.0f y ≥ media + %.1f σ",
                                                             d.parameters.absoluteThreshold, d.parameters.sigmaK))
                }
                .listRowBackground(Theme.panel)
            }

            Section {
                Toggle("Mostrar píxeles calientes descartados", isOn: $showHot)
                    .tint(Theme.accent)
                if visible.isEmpty {
                    Text("Ningún evento candidato en esta sesión.")
                        .foregroundStyle(Theme.secondaryText)
                }
                ForEach(visible) { event in
                    EventRow(event: event, directory: SessionStore.directory(for: session))
                }
            } header: {
                Text("Eventos")
            } footer: {
                Text("Un candidato es un grupo de píxeles brillantes en un dark frame. Puede deberse a una partícula, pero también a ruido o radiactividad natural: no es una detección confirmada.")
            }
            .listRowBackground(Theme.panel)
        }
        .scrollContentBackground(.hidden)
        .instrumentScreen()
        .navigationTitle("Eventos")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            let url = EventStore.url(in: SessionStore.directory(for: session))
            if FileManager.default.fileExists(atPath: url.path()) {
                ShareLink(item: url) { Label("events.csv", systemImage: "square.and.arrow.up") }
            }
        }
        .task { events = EventStore.read(from: SessionStore.directory(for: session)) }
    }
}

private struct EventRow: View {
    let event: CandidateEvent
    let directory: URL
    @State private var image: CGImage?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let image {
                    Image(decorative: image, scale: 1)
                        .interpolation(.none)
                        .resizable()
                } else {
                    Color.black
                }
            }
            .frame(width: 72, height: 72)
            .clipShape(.rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.15)))

            VStack(alignment: .leading, spacing: 3) {
                Text("#\(event.id) · \(event.kind.label)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(event.kind == .hotPixel ? Theme.secondaryText : .white)
                Text("t = \(String(format: "%.1f", event.t)) s · frame \(event.frameIndex)")
                Text("(\(Int(event.x)), \(Int(event.y))) · \(event.pixelCount) px · pico \(event.peak)")
                Text("alargamiento \(String(format: "%.1f", event.elongation)) · \(event.width)×\(event.height)")
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.secondaryText)
        }
        .task { image = Self.stretched(directory.appending(path: event.cropFile)) }
    }

    /// Carga el recorte y estira el contraste (mín→0, máx→255) solo para verlo.
    nonisolated static func stretched(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h)
        let drawn = pixels.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn, let lo = pixels.min(), let hi = pixels.max(), hi > lo else { return image }
        let scale = 255 / Double(hi - lo)
        for i in pixels.indices { pixels[i] = UInt8(min(255, Double(pixels[i] - lo) * scale)) }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return image }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: w,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}
