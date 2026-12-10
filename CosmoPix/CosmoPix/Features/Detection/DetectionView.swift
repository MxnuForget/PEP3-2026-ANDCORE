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
    @AppStorage(InterfaceMode.scientificKey) private var scientific = false
    @State private var gallery: [GalleryItem] = []
    @State private var filter: Filter = .all

    enum Filter: String, CaseIterable {
        case all = "Todos", tracks = "Trazas", points = "Destellos"
    }

    private var analyzedSessions: [ExperimentSession] {
        store.sessions.filter { $0.detection != nil }
    }

    private var visible: [GalleryItem] {
        switch filter {
        case .all: gallery
        case .tracks: gallery.filter { $0.event.kind == .track }
        case .points: gallery.filter { $0.event.kind == .point }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if gallery.isEmpty {
                        PendingModuleView(
                            title: "Todavía no hay destellos",
                            systemImage: "sparkles",
                            priority: capture.isRunning ? "Observando: \(capture.candidates) destello(s) hasta ahora" : "El detector está listo",
                            detail: "Empieza una observación en la pestaña Observar. Cada destello que encuentre aparecerá aquí."
                        )
                    } else {
                        intro
                        Picker("Filtro", selection: $filter) {
                            ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)], spacing: 12) {
                            ForEach(visible) { item in
                                NavigationLink {
                                    EventDetailView(event: item.event, directory: item.directory)
                                } label: {
                                    GalleryCell(item: item)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !analyzedSessions.isEmpty {
                        Text("Por sesión")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .padding(.top, 8)
                        ForEach(analyzedSessions) { session in
                            NavigationLink(value: session) { SessionDetectionRow(session: session) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                .padding()
            }
            .instrumentScreen()
            .navigationTitle("Eventos")
            .navigationDestination(for: ExperimentSession.self) { SessionEventsView(session: $0) }
            .onAppear { store.reload() }
            .task(id: store.totalCandidates) { gallery = await GalleryItem.load(analyzedSessions) }
        }
    }

    private var intro: some View {
        HStack(spacing: 10) {
            legend(.track)
            legend(.point)
        }
    }

    private func legend(_ kind: CandidateEvent.Kind) -> some View {
        let count = gallery.filter { $0.event.kind == kind }.count
        return HStack(spacing: 10) {
            IconBadge(systemImage: kind.icon, tint: kind.tint, size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text("\(count)").font(.title2.weight(.bold).monospacedDigit()).foregroundStyle(.white)
                Text(kind == .track ? "con traza" : "destellos").font(.caption).foregroundStyle(Theme.secondaryText)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .cardBackground(tint: kind.tint, radius: 16)
    }
}

/// Un evento de la galería con la carpeta de su sesión.
struct GalleryItem: Identifiable, Sendable {
    let event: CandidateEvent
    let directory: URL
    let date: Date
    var id: String { directory.lastPathComponent + "#\(event.id)" }

    static func load(_ sessions: [ExperimentSession]) async -> [GalleryItem] {
        await Task.detached(priority: .utility) {
            sessions.flatMap { session in
                let dir = SessionStore.directory(for: session)
                return EventStore.read(from: dir)
                    .filter { $0.kind != .hotPixel }
                    .map { GalleryItem(event: $0, directory: dir, date: session.startDate.addingTimeInterval($0.t)) }
            }
            .sorted { $0.date > $1.date }
        }.value
    }
}

private struct GalleryCell: View {
    let item: GalleryItem
    @State private var image: CGImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                if let image {
                    Image(decorative: image, scale: 1).interpolation(.none).resizable()
                } else {
                    Color.black
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 12))
            .overlay(alignment: .topTrailing) {
                Image(systemName: item.event.kind.icon)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(5)
                    .background(item.event.kind.tint, in: Circle())
                    .padding(5)
            }
            Text(item.event.kind.shortName)
                .font(.caption.weight(.bold))
                .foregroundStyle(item.event.kind.tint)
            Text(item.date.formatted(.dateTime.day().month().hour().minute()))
                .font(.caption2)
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(8)
        .cardBackground(tint: item.event.kind.tint, radius: 16)
        .task {
            let url = item.directory.appending(path: item.event.cropFile)
            image = await Task.detached(priority: .utility) { EventImages.heat(url) }.value
        }
    }
}

private struct SessionDetectionRow: View {
    let session: ExperimentSession

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(systemImage: "moon.stars.fill", tint: Theme.violet, size: 38)
            VStack(alignment: .leading, spacing: 3) {
                Text(session.startDate.formatted(date: .abbreviated, time: .shortened))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                if let d = session.detection {
                    Text("\(d.candidateCount) destellos · \(d.trackCount) con traza · \(session.durationLabel)")
                        .font(.caption)
                        .foregroundStyle(d.candidateCount > 0 ? Theme.cyan : Theme.secondaryText)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
        }
        .padding(12)
        .cardBackground(tint: Theme.violet, radius: 16)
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
                    let directory = SessionStore.directory(for: session)
                    NavigationLink {
                        EventDetailView(event: event, directory: directory)
                    } label: {
                        EventRow(event: event, directory: directory)
                    }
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
                Text("#\(event.id) · \(event.kind.friendlyName)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(event.kind == .hotPixel ? Theme.secondaryText : .white)
                Text("t = \(String(format: "%.1f", event.t)) s · frame \(event.frameIndex)")
                Text("(\(Int(event.x)), \(Int(event.y))) · \(event.pixelCount) px · pico \(event.peak)")
                Text("alargamiento \(String(format: "%.1f", event.elongation)) · \(event.width)×\(event.height)")
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.secondaryText)
        }
        .task {
            let url = directory.appending(path: event.cropFile)
            image = await Task.detached(priority: .utility) { EventImages.heat(url) }.value
        }
    }
}
