//
//  DashboardView.swift
//  CosmoPix
//
//  Pantalla 1 (Inicio): presenta el proyecto a alguien que no sabe nada de
//  rayos cósmicos. Primero lo llamativo (números grandes, el mejor evento),
//  después la explicación en tarjetas cortas y al final el estado del equipo.
//  Todos los números son lecturas reales.
//

import AVFoundation
import SwiftUI

struct DashboardView: View {
    @Environment(CameraAuthorization.self) private var camera
    @Environment(DeviceMonitor.self) private var device
    @Environment(CaptureController.self) private var capture
    @Environment(SessionStore.self) private var store
    @AppStorage(InterfaceMode.scientificKey) private var scientific = false
    @State private var cameras: [CameraInfo] = []
    @State private var showSettings = false
    @State private var featured: FeaturedEvent?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    hero
                    stats
                    if let featured { FeaturedEventCard(featured: featured) }
                    CosmicRayStory()
                    HowItWorks()
                    NetworkCard()
                    deviceStatus
                }
                .padding()
            }
            .instrumentScreen()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Ajustes", systemImage: "gearshape") { showSettings = true }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .onAppear {
                device.refresh()
                cameras = CameraInventory.discover()
            }
            .task(id: store.totalCandidates) { featured = await FeaturedEvent.find(in: store.sessions) }
            .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
                device.refresh()
            }
            .refreshable {
                store.reload()
                device.refresh()
                camera.refresh()
                cameras = CameraInventory.discover()
            }
        }
    }

    // MARK: - Secciones

    private var hero: some View {
        VStack(spacing: 10) {
            CosmicShowerIllustration()
                .frame(height: 150)
            Text("CosmoPix")
                .font(.system(size: 44, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.cosmicGradient)
            Text("Tu iPhone convertido en un\ndetector de rayos cósmicos")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            Text("Proyecto ANDCORE · Grupo ORION X")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.secondaryText)
            if capture.isRunning {
                StatusChip(text: "Observando ahora mismo", systemImage: "dot.radiowaves.left.and.right", tint: Theme.ok)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var stats: some View {
        let hours = store.sessions.reduce(0.0) { $0 + ($1.detection?.exposedSeconds ?? 0) } / 3600
        return Grid(horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                StatTile(value: "\(store.totalCandidates)", label: "Destellos detectados",
                         systemImage: "sparkles", tint: Theme.cyan)
                StatTile(value: "\(store.totalTracks)", label: "Posibles partículas con traza",
                         systemImage: "bolt.fill", tint: Theme.magenta)
            }
            GridRow {
                StatTile(value: String(format: hours < 10 ? "%.1f h" : "%.0f h", hours), label: "Horas mirando al cielo",
                         systemImage: "clock.fill", tint: Theme.violet)
                StatTile(value: Self.compact(store.totalFrames), label: "Fotos del sensor analizadas",
                         systemImage: "photo.stack.fill", tint: Theme.amber)
            }
        }
    }

    @ViewBuilder
    private var deviceStatus: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Estado del equipo")
                .font(.headline)
                .foregroundStyle(.white)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    StatusChip(text: device.thermalLabel, systemImage: "thermometer.medium", tint: thermalColor)
                    StatusChip(text: device.batteryLabel, systemImage: "battery.75percent", tint: Theme.ok)
                    StatusChip(text: device.storageLabel + " libres", systemImage: "internaldrive", tint: Theme.cyan)
                    StatusChip(text: camera.isAuthorized ? "Cámara lista" : "Cámara sin permiso",
                               systemImage: "camera.fill", tint: camera.isAuthorized ? Theme.ok : Theme.warn)
                }
            }
            PermissionButton()
            if scientific {
                Panel(title: "Sensor", systemImage: "camera.aperture") {
                    MetricRow(label: "Cámaras detectadas", value: cameras.isEmpty ? "Ninguna" : "\(cameras.count)")
                    MetricRow(label: "Sesiones registradas", value: "\(store.sessions.count)")
                    MetricRow(label: "Frames procesados", value: "\(store.totalFrames)")
                    MetricRow(label: "Eventos candidatos", value: "\(store.totalCandidates)")
                    Text("Candidatos = grupos de píxeles brillantes que no son píxeles calientes. No son detecciones confirmadas de partículas.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
    }

    private var thermalColor: Color {
        switch device.thermalState {
        case .nominal: Theme.ok
        case .fair: .yellow
        case .serious: Theme.warn
        default: Theme.bad
        }
    }

    static func compact(_ n: Int) -> String {
        n >= 10_000 ? String(format: "%.1f mil", Double(n) / 1000) : "\(n)"
    }
}

// MARK: - Ilustración

/// Una partícula que llega desde arriba, choca con la atmósfera y se divide en una lluvia
/// que cae sobre el teléfono. Es solo un dibujo explicativo, animado.
struct CosmicShowerIllustration: View {
    @Environment(CaptureController.self) private var capture

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: capture.isRunning)) { context in
            Canvas { ctx, size in
                let t = context.date.timeIntervalSinceReferenceDate
                let progress = (t.truncatingRemainder(dividingBy: 3.2)) / 3.2
                let mid = size.width / 2
                let atmosphere = size.height * 0.32
                let phoneTop = size.height * 0.78

                // Atmósfera
                let band = CGRect(x: 0, y: atmosphere - 6, width: size.width, height: 12)
                ctx.fill(Path(roundedRect: band, cornerRadius: 6),
                         with: .linearGradient(Gradient(colors: [.clear, Theme.cyan.opacity(0.35), .clear]),
                                               startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: size.width, y: 0)))

                // Teléfono
                let phone = CGRect(x: mid - 22, y: phoneTop, width: 44, height: size.height - phoneTop)
                ctx.fill(Path(roundedRect: phone, cornerRadius: 8), with: .color(.white.opacity(0.15)))
                ctx.stroke(Path(roundedRect: phone, cornerRadius: 8), with: .color(.white.opacity(0.5)), lineWidth: 1.5)

                // Rayo primario (0 → 0.35) y lluvia secundaria (0.35 → 1)
                let primaryEnd = min(1, progress / 0.35)
                let top = CGPoint(x: mid + 40, y: 0)
                let hit = CGPoint(x: mid + 8, y: atmosphere)
                let head = CGPoint(x: top.x + (hit.x - top.x) * primaryEnd, y: top.y + (hit.y - top.y) * primaryEnd)
                var primary = Path(); primary.move(to: top); primary.addLine(to: head)
                ctx.stroke(primary, with: .color(Theme.amber), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                ctx.fill(Path(ellipseIn: CGRect(x: head.x - 5, y: head.y - 5, width: 10, height: 10)), with: .color(Theme.amber))

                if progress > 0.35 {
                    let p = (progress - 0.35) / 0.65
                    if p < 0.25 {
                        let r = 8 + 30 * p
                        ctx.fill(Path(ellipseIn: CGRect(x: hit.x - r, y: hit.y - r, width: 2 * r, height: 2 * r)),
                                 with: .color(Theme.amber.opacity(0.5 * (1 - p * 4))))
                    }
                    let spread: [Double] = [-110, -60, -25, 0, 30, 70, 115]
                    for (i, dx) in spread.enumerated() {
                        let end = CGPoint(x: hit.x + dx, y: phoneTop + (i == 3 ? 20 : 0))
                        let cur = CGPoint(x: hit.x + (end.x - hit.x) * p, y: hit.y + (end.y - hit.y) * p)
                        var line = Path(); line.move(to: hit); line.addLine(to: cur)
                        let color = i == 3 ? Theme.magenta : (i.isMultiple(of: 2) ? Theme.cyan : Theme.violet)
                        ctx.stroke(line, with: .color(color.opacity(0.85)), style: StrokeStyle(lineWidth: i == 3 ? 2.5 : 1.5, lineCap: .round))
                        ctx.fill(Path(ellipseIn: CGRect(x: cur.x - 2.5, y: cur.y - 2.5, width: 5, height: 5)), with: .color(color))
                    }
                    if p > 0.9 {
                        ctx.fill(Path(ellipseIn: CGRect(x: mid + 8 - 6, y: phoneTop + 14, width: 12, height: 12)),
                                 with: .color(Theme.magenta.opacity(0.9)))
                    }
                }
            }
        }
        .accessibilityLabel("Animación: un rayo cósmico choca con la atmósfera y produce una lluvia de partículas que llega al teléfono")
    }
}

// MARK: - Explicación

/// "¿Qué es un rayo cósmico?" en tarjetas que se deslizan.
private struct CosmicRayStory: View {
    private struct Page: Identifiable {
        let id: Int
        let icon: String
        let tint: Color
        let title: String
        let text: String
    }

    private let pages: [Page] = [
        Page(id: 1, icon: "sparkles", tint: Theme.amber, title: "Vienen del espacio",
             text: "Los rayos cósmicos son partículas que viajan casi a la velocidad de la luz. Las lanzan el Sol, estrellas que explotan y galaxias lejanas."),
        Page(id: 2, icon: "cloud.fill", tint: Theme.cyan, title: "Chocan con el aire",
             text: "Al llegar a la Tierra chocan con la atmósfera y se rompen en una lluvia de partículas más pequeñas que cae hacia el suelo."),
        Page(id: 3, icon: "figure.stand", tint: Theme.violet, title: "Nos atraviesan",
             text: "Algunas, los muones, llegan hasta nosotros: cerca de una por minuto cruza cada centímetro cuadrado de tu cuerpo. En Cochabamba, a 2 560 m, llegan más que a nivel del mar."),
        Page(id: 4, icon: "iphone.gen3", tint: Theme.magenta, title: "Tu iPhone puede verlas",
             text: "Si tapamos la cámara, el sensor queda a oscuras. Cuando una partícula lo cruza, enciende unos píxeles: un destello que la app detecta."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("¿Qué es un rayo cósmico?")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(pages) { page in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                IconBadge(systemImage: page.icon, tint: page.tint, size: 48)
                                Spacer()
                                Text("\(page.id)/\(pages.count)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Theme.secondaryText)
                            }
                            Text(page.title)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                            Text(page.text)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(18)
                        .frame(width: 280, height: 250, alignment: .topLeading)
                        .cardBackground(tint: page.tint)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            Label("Desliza para ver más", systemImage: "hand.draw")
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
        }
    }
}

/// Los tres pasos del experimento.
private struct HowItWorks: View {
    var body: some View {
        Panel(title: "¿Cómo funciona?", systemImage: "gearshape.2.fill", tint: Theme.violet) {
            step(1, "Tapamos la cámara", "Con cinta negra, para que no entre nada de luz.", "hand.raised.fill", Theme.amber)
            step(2, "Tomamos miles de fotos oscuras", "Dos fotos por segundo, durante horas.", "camera.fill", Theme.cyan)
            step(3, "Buscamos destellos", "La app revisa cada foto y separa las partículas del ruido.", "sparkle.magnifyingglass", Theme.magenta)
            step(4, "Contamos y calculamos", "Con estadística de Poisson medimos cuántas llegan por hora.", "chart.bar.fill", Theme.ok)
        }
    }

    private func step(_ n: Int, _ title: String, _ text: String, _ icon: String, _ tint: Color) -> some View {
        HStack(spacing: 14) {
            IconBadge(systemImage: icon, tint: tint, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                Text(text).font(.footnote).foregroundStyle(Theme.secondaryText)
            }
        }
    }
}

/// Redes de detectores en el mundo y la meta del proyecto.
private struct NetworkCard: View {
    var body: some View {
        Panel(title: "Una red de detectores", systemImage: "globe.americas.fill", tint: Theme.cyan) {
            Text("En el mundo hay redes que juntan datos de muchos detectores para estudiar los rayos cósmicos, como **LAGO** (Latin American Giant Observatory) en Latinoamérica y **CREDO**, que usa teléfonos móviles.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
            FunFact(text: "La meta de ANDCORE: que la universidad aporte sus propios datos a esta investigación mundial, empezando con un iPhone y una Raspberry Pi.",
                    systemImage: "flag.fill", tint: Theme.ok)
        }
    }
}

// MARK: - Evento destacado

/// El mejor evento guardado: el de traza más alargada o, si no hay, el más brillante.
struct FeaturedEvent: Sendable {
    let event: CandidateEvent
    let directory: URL
    let session: ExperimentSession

    static func find(in sessions: [ExperimentSession]) async -> FeaturedEvent? {
        await Task.detached(priority: .utility) {
            var best: FeaturedEvent?
            func score(_ e: CandidateEvent) -> Double {
                (e.kind == .track ? 1000 : 0) + e.elongation * 10 + Double(e.peak) / 10
            }
            for session in sessions where (session.detection?.candidateCount ?? 0) > 0 {
                let dir = SessionStore.directory(for: session)
                for e in EventStore.read(from: dir) where e.kind != .hotPixel {
                    if best == nil || score(e) > score(best!.event) {
                        best = FeaturedEvent(event: e, directory: dir, session: session)
                    }
                }
            }
            return best
        }.value
    }
}

private struct FeaturedEventCard: View {
    let featured: FeaturedEvent
    @State private var image: CGImage?

    var body: some View {
        NavigationLink {
            EventDetailView(event: featured.event, directory: featured.directory)
        } label: {
            HStack(spacing: 14) {
                Group {
                    if let image {
                        Image(decorative: image, scale: 1).interpolation(.none).resizable()
                    } else {
                        Color.black
                    }
                }
                .frame(width: 96, height: 96)
                .clipShape(.rect(cornerRadius: 14))
                .shadow(color: featured.event.kind.tint.opacity(0.6), radius: 12)

                VStack(alignment: .leading, spacing: 6) {
                    Text("NUESTRO MEJOR EVENTO")
                        .font(.caption2.weight(.heavy))
                        .tracking(1.2)
                        .foregroundStyle(Theme.amber)
                    Text(featured.event.kind.friendlyName)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("\(featured.event.pixelCount) píxeles encendidos · \(featured.session.startDate.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                    Label("Ver de cerca", systemImage: "arrow.right.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.cyan)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .cardBackground(tint: Theme.amber)
        }
        .buttonStyle(.plain)
        .task {
            let url = featured.directory.appending(path: featured.event.cropFile)
            image = await Task.detached(priority: .utility) { EventImages.heat(url) }.value
        }
    }
}

/// Pide el permiso o, si fue denegado, lleva a Ajustes del sistema.
struct PermissionButton: View {
    @Environment(CameraAuthorization.self) private var camera
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch camera.status {
        case .notDetermined:
            Button("Permitir el uso de la cámara", systemImage: "camera") {
                Task { await camera.request() }
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundStyle(.black)
        case .denied, .restricted:
            Button("Abrir Ajustes para permitir la cámara", systemImage: "gear") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.bordered)
            .tint(Theme.warn)
        default:
            EmptyView()
        }
    }
}

#Preview {
    DashboardView()
        .environment(CameraAuthorization())
        .environment(DeviceMonitor())
        .environment(CaptureController())
        .environment(SessionStore())
        .environment(PiUploader())
        .preferredColorScheme(.dark)
}
