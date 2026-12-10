//
//  CaptureView.swift
//  CosmoPix
//
//  Pantalla 2 (Observar): un botón grande para empezar, la duración y la vista
//  en vivo del sensor. La configuración experimental, la telemetría y los
//  límites de cada cámara quedan en "Detalles técnicos".
//

import SwiftUI

struct CaptureView: View {
    @Environment(CameraAuthorization.self) private var camera
    @Environment(CaptureController.self) private var capture
    @Environment(SessionStore.self) private var store
    @Environment(DeviceMonitor.self) private var device
    @Environment(PiUploader.self) private var uploader

    @AppStorage(AppSettings.Key.exposureSeconds) private var exposure = AppSettings.Default.exposureSeconds
    @AppStorage(AppSettings.Key.isoMode) private var isoMode = AppSettings.Default.isoMode
    @AppStorage(AppSettings.Key.saveEveryNthFrame) private var saveEvery = AppSettings.Default.saveEveryNthFrame
    @AppStorage(AppSettings.Key.maxDurationMinutes) private var maxMinutes = AppSettings.Default.maxDurationMinutes
    @AppStorage(InterfaceMode.scientificKey) private var scientific = false

    @State private var cameras: [CameraInfo] = []
    @State private var showTechnical = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if camera.isAuthorized {
                        if !capture.isRunning { checklist }
                        StartButton()
                        if !capture.isRunning { durationPicker }
                        if capture.current != nil { liveCounters }
                        if capture.current != nil, let image = capture.liveImage {
                            LiveSensorPanel(image: image, block: capture.liveBlock, markers: capture.liveMarkers,
                                            now: capture.now, running: capture.isRunning)
                        }
                        PiStatusCard()
                        technical
                    } else {
                        Panel(title: "Necesitamos la cámara", systemImage: "lock.fill", tint: Theme.amber) {
                            Text("CosmoPix usa el sensor de la cámara como detector. No toma fotos de ti ni de tu entorno: la cámara va tapada.")
                                .font(.subheadline)
                                .foregroundStyle(.white)
                            PermissionButton()
                        }
                    }
                }
                .padding()
            }
            .instrumentScreen()
            .navigationTitle("Observar")
            .onAppear {
                cameras = CameraInventory.discover()
                showTechnical = scientific
            }
            .onChange(of: camera.status) { cameras = CameraInventory.discover() }
        }
    }

    // MARK: - Secciones

    private var checklist: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Antes de empezar")
                .font(.headline)
                .foregroundStyle(.white)
            HStack(spacing: 10) {
                ChecklistItem(icon: "hand.raised.fill", text: "Tapa la cámara trasera", tint: Theme.amber)
                ChecklistItem(icon: "iphone.gen3.slash", text: "Ponlo boca abajo", tint: Theme.violet)
                ChecklistItem(icon: "bolt.fill", text: "Conéctalo al cargador", tint: Theme.ok)
            }
            FunFact(text: "No salgas de la app mientras observa: iOS apaga la cámara cuando la app pasa a segundo plano. La pantalla se queda encendida sola.",
                    systemImage: "info.circle.fill", tint: Theme.cyan)
        }
    }

    private var durationPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("¿Cuánto tiempo observamos?")
                .font(.headline)
                .foregroundStyle(.white)
            HStack(spacing: 8) {
                ForEach([(15, "15 min"), (60, "1 hora"), (180, "3 horas"), (0, "Sin límite")], id: \.0) { value, label in
                    Button {
                        maxMinutes = value
                    } label: {
                        Text(label)
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .foregroundStyle(maxMinutes == value ? .black : .white)
                            .background(maxMinutes == value ? AnyShapeStyle(Theme.auroraGradient) : AnyShapeStyle(Theme.panel),
                                        in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }
            }
            Text("Entre más tiempo, más partículas y mejores estadísticas. Para la noche, elige «Sin límite».")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var liveCounters: some View {
        let count = capture.isRunning ? capture.candidates : (capture.current?.detection?.candidateCount ?? capture.candidates)
        let seconds = capture.isRunning ? capture.elapsed : (capture.current?.duration ?? 0)
        return VStack(spacing: 12) {
            if capture.lightLeakSuspected {
                Label("Parece que entra luz: revisa que la cámara esté bien tapada.", systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.warn)
            }
            Grid(horizontalSpacing: 12) {
                GridRow {
                    StatTile(value: Duration.seconds(seconds).formatted(.time(pattern: .hourMinuteSecond)),
                             label: capture.isRunning ? "Tiempo observando" : "Duró", systemImage: "timer", tint: Theme.violet)
                    StatTile(value: "\(count)", label: "Destellos encontrados", systemImage: "sparkles", tint: Theme.magenta)
                }
            }
            if scientific {
                StatTile(value: "\(capture.frames)", label: "Fotos del sensor analizadas", systemImage: "photo.stack", tint: Theme.cyan)
            }
        }
    }

    private var technical: some View {
        VStack(spacing: 14) {
            Button {
                withAnimation(.snappy) { showTechnical.toggle() }
            } label: {
                HStack {
                    Label("Detalles técnicos", systemImage: "slider.horizontal.3")
                        .font(.headline)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .rotationEffect(.degrees(showTechnical ? 180 : 0))
                }
                .foregroundStyle(Theme.secondaryText)
                .padding(14)
                .cardBackground(tint: .gray)
            }
            .buttonStyle(.plain)

            if showTechnical {
                configuration
                if capture.current != nil { telemetry }
                if let applied = capture.current?.settings { AppliedSettingsPanel(settings: applied) }
                cameraInventory
            }
        }
    }

    private var configuration: some View {
        Panel(title: "Configuración experimental", systemImage: "slider.horizontal.3", tint: Theme.violet) {
            LabeledContent("Exposición por foto") {
                Picker("Exposición", selection: $exposure) {
                    Text("1/30 s").tag(1.0 / 30)
                    Text("1/10 s").tag(0.1)
                    Text("1/4 s").tag(0.25)
                    Text("1/2 s (máx. estable)").tag(0.5)
                }
            }
            LabeledContent("Ganancia (ISO)") {
                Picker("ISO", selection: $isoMode) {
                    Text("Máxima").tag(CaptureConfiguration.ISOMode.maximum.rawValue)
                    Text("Media").tag(CaptureConfiguration.ISOMode.medium.rawValue)
                    Text("Mínima").tag(CaptureConfiguration.ISOMode.minimum.rawValue)
                }
            }
            Stepper(value: $saveEvery, in: 1...100) {
                MetricRow(label: "Guardar 1 de cada", value: "\(saveEvery) frames")
            }
            Text("Máximo estable medido en el iPhone 15 Pro Max: 0.5 s. Con exposiciones mayores el servicio de cámara de iOS se reinicia. Los primeros ~10 frames usan autoexposición mientras la cámara aplica el modo manual.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
        .foregroundStyle(Theme.secondaryText)
        .tint(Theme.accent)
        .disabled(capture.isRunning || capture.isBusy)
    }

    private var telemetry: some View {
        Panel(title: capture.isRunning ? "Telemetría en vivo" : "Última sesión", systemImage: "waveform.path.ecg") {
            if capture.exposureMismatch {
                Label("La exposición real no coincide con la configurada: la cámara no respeta el modo manual.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.warn)
            }
            MetricRow(label: "Frames procesados", value: "\(capture.frames)")
            MetricRow(label: "Frames descartados", value: "\(capture.dropped)",
                      color: capture.dropped > 0 ? Theme.warn : .white)
            MetricRow(label: "Frames guardados (PNG)", value: "\(capture.saved)")
            MetricRow(label: "Frames analizados", value: "\(capture.analyzed)")
            MetricRow(label: "Exposición real (EXIF)", value: capture.lastExposure?.exposureLabel ?? "—")
            MetricRow(label: "ISO real (EXIF)", value: capture.lastISO.map { String(format: "%.0f", $0) } ?? "—")
            MetricRow(label: "Luminancia media", value: String(format: "%.2f / 255", capture.lastMean),
                      color: capture.lightLeakSuspected ? Theme.warn : .white)
            MetricRow(label: "Luminancia máxima", value: String(format: "%.0f / 255", capture.lastMax))
            MetricRow(label: "Estado térmico", value: device.thermalLabel)
            if let reason = capture.current?.endReason, !capture.isRunning {
                MetricRow(label: "Fin", value: reason)
            }
        }
    }

    @ViewBuilder
    private var cameraInventory: some View {
        if cameras.isEmpty {
            Panel(title: "Cámaras", systemImage: "camera") {
                Text("No se detectaron cámaras. Si estás en el simulador es lo esperado.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        ForEach(cameras) { CameraParametersPanel(info: $0) }
    }
}

/// Paso de la lista "Antes de empezar".
private struct ChecklistItem: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        VStack(spacing: 8) {
            IconBadge(systemImage: icon, tint: tint, size: 44)
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .cardBackground(tint: tint, radius: 16)
    }
}

/// Botón circular grande: empieza o detiene la observación. Late mientras observa.
private struct StartButton: View {
    @Environment(CaptureController.self) private var capture
    @Environment(SessionStore.self) private var store
    @Environment(DeviceMonitor.self) private var device
    @Environment(PiUploader.self) private var uploader
    @AppStorage(AppSettings.Key.exposureSeconds) private var exposure = AppSettings.Default.exposureSeconds
    @AppStorage(AppSettings.Key.isoMode) private var isoMode = AppSettings.Default.isoMode
    @AppStorage(AppSettings.Key.saveEveryNthFrame) private var saveEvery = AppSettings.Default.saveEveryNthFrame
    @AppStorage(AppSettings.Key.maxDurationMinutes) private var maxMinutes = AppSettings.Default.maxDurationMinutes
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 10) {
            Button(action: toggle) {
                ZStack {
                    if capture.isRunning {
                        ForEach(0..<2) { i in
                            Circle()
                                .stroke(Theme.magenta.opacity(0.5), lineWidth: 2)
                                .scaleEffect(pulse ? 1.35 : 1)
                                .opacity(pulse ? 0 : 1)
                                .animation(.easeOut(duration: 2).repeatForever(autoreverses: false).delay(Double(i)), value: pulse)
                        }
                    }
                    Circle()
                        .fill(capture.isRunning
                              ? LinearGradient(colors: [Theme.bad, Theme.magenta], startPoint: .top, endPoint: .bottom)
                              : LinearGradient(colors: [Theme.cyan, Theme.violet], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .shadow(color: (capture.isRunning ? Theme.magenta : Theme.cyan).opacity(0.6), radius: 24)
                    VStack(spacing: 6) {
                        Image(systemName: capture.isRunning ? "stop.fill" : "sparkles")
                            .font(.system(size: 40, weight: .bold))
                        Text(capture.isBusy ? "Preparando…" : capture.isRunning ? "Detener" : "Empezar a\nobservar")
                            .font(.headline)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.white)
                }
                .frame(width: 190, height: 190)
            }
            .buttonStyle(.plain)
            .disabled(capture.isBusy)
            .sensoryFeedback(.impact, trigger: capture.isRunning)

            if capture.isRunning {
                Text("Observando… deja el teléfono quieto y boca abajo")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.secondaryText)
            }
            if case .failed(let message) = capture.phase {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.bad)
            }
        }
        .padding(.vertical, 8)
        .onAppear { pulse = capture.isRunning }
        .onChange(of: capture.isRunning) { _, running in pulse = running }
    }

    private func toggle() {
        if capture.isRunning {
            Task {
                await capture.stop(reason: "Detenida por el usuario", thermalState: device.thermalLabel)
                uploader.syncNow()
            }
        } else {
            let config = CaptureConfiguration(
                exposureSeconds: exposure,
                isoMode: CaptureConfiguration.ISOMode(rawValue: isoMode) ?? .maximum,
                saveEveryNthFrame: saveEvery,
                maxDurationMinutes: maxMinutes
            )
            Task { await capture.start(config: config, detection: AppSettings.detectionParameters(), thermalState: device.thermalLabel, store: store) }
        }
    }
}

/// Vista en vivo del sensor tapado. No es la imagen de la cámara tal cual (sería negra):
/// cada punto es el píxel más brillante de un bloque y el brillo está multiplicado por 8.
struct LiveSensorPanel: View {
    let image: CGImage
    let block: Int
    let markers: [CaptureController.LiveMarker]
    let now: Date
    let running: Bool

    var body: some View {
        Panel(title: running ? "El sensor en vivo" : "Última imagen del sensor", systemImage: "dot.viewfinder", tint: Theme.magenta) {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .overlay {
                    GeometryReader { geo in
                        ForEach(markers) { marker in
                            let age = now.timeIntervalSince(marker.date)
                            Circle()
                                .stroke(Theme.magenta, lineWidth: 2.5)
                                .frame(width: 34, height: 34)
                                .position(x: marker.point.x * geo.size.width, y: marker.point.y * geo.size.height)
                                .opacity(max(0.25, 1 - age / CaptureController.markerLifetime))
                        }
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if running {
                        Label("EN VIVO", systemImage: "circle.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.red)
                            .padding(6)
                            .background(.black.opacity(0.6), in: Capsule())
                            .padding(6)
                    }
                }
                .clipShape(.rect(cornerRadius: 8))
                .animation(.easeOut(duration: 0.3), value: markers.map(\.id))
            if let latest = markers.last, now.timeIntervalSince(latest.date) < 5 {
                Label("¡Nuevo destello detectado!", systemImage: "sparkle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
            Text("Así ve el sensor la oscuridad. Los puntitos fijos son píxeles defectuosos; cuando aparece un destello nuevo, lo marcamos con un círculo.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
    }
}

/// Lo que realmente quedó configurado en la cámara.
struct AppliedSettingsPanel: View {
    let settings: AppliedCaptureSettings

    var body: some View {
        Panel(title: "Parámetros aplicados", systemImage: "checklist") {
            MetricRow(label: "Cámara", value: settings.cameraName)
            MetricRow(label: "Resolución", value: "\(settings.width)×\(settings.height)")
            MetricRow(label: "Exposición", value: settings.exposureSeconds.exposureLabel)
            MetricRow(label: "Duración de frame", value: settings.frameDurationSeconds.exposureLabel)
            MetricRow(label: "ISO", value: String(format: "%.0f", settings.iso))
            MetricRow(label: "Foco bloqueado", value: settings.focusLocked ? "Sí" : "No")
            MetricRow(label: "Balance de blancos bloqueado", value: settings.whiteBalanceLocked ? "Sí" : "No")
            MetricRow(label: "Estabilización / HDR / Low-light", value: [
                settings.stabilizationOff ? "off" : "ON",
                settings.hdrOff ? "off" : "ON",
                settings.lowLightBoostOff ? "off" : "ON",
            ].joined(separator: " / "))
        }
    }
}

/// Límites reales de una cámara, leídos de AVCaptureDevice.
struct CameraParametersPanel: View {
    let info: CameraInfo

    var body: some View {
        Panel(title: "\(info.name) · \(info.position)", systemImage: "camera.aperture") {
            MetricRow(label: "ISO (formato activo)", value: "\(Int(info.minISO)) – \(Int(info.maxISO))")
            MetricRow(label: "Exposición (formato activo)",
                      value: "\(info.minExposure.exposureLabel) – \(info.activeMaxExposure.exposureLabel)")
            MetricRow(label: "Exposición máx. (todos los formatos)", value: info.bestMaxExposure.exposureLabel)
            MetricRow(label: "Exposición manual", value: info.supportsCustomExposure ? "Sí" : "No",
                      color: info.supportsCustomExposure ? Theme.ok : Theme.bad)
            MetricRow(label: "Bloqueo de foco", value: info.supportsFocusLock ? "Sí" : "No")
            MetricRow(label: "Video máx.", value: info.maxVideoDimensions.label)
            MetricRow(label: "Foto máx.",
                      value: "\(info.maxPhotoDimensions.label) (\(String(format: "%.0f", info.maxPhotoDimensions.megapixels)) MP)")
            MetricRow(label: "Formatos disponibles", value: "\(info.formatCount)")
        }
    }
}

#Preview {
    CaptureView()
        .environment(PiUploader())
        .environment(CameraAuthorization())
        .environment(CaptureController())
        .environment(SessionStore())
        .environment(DeviceMonitor())
        .preferredColorScheme(.dark)
}
