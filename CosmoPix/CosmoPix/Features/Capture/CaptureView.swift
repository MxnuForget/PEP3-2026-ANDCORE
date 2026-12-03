//
//  CaptureView.swift
//  CosmoPix
//
//  Pantalla 2: configuración experimental, control de la sesión de
//  dark frames y telemetría en vivo. También muestra los límites reales
//  de cada cámara del dispositivo.
//

import SwiftUI

struct CaptureView: View {
    @Environment(CameraAuthorization.self) private var camera
    @Environment(CaptureController.self) private var capture
    @Environment(SessionStore.self) private var store
    @Environment(DeviceMonitor.self) private var device

    @AppStorage(AppSettings.Key.exposureSeconds) private var exposure = AppSettings.Default.exposureSeconds
    @AppStorage(AppSettings.Key.isoMode) private var isoMode = AppSettings.Default.isoMode
    @AppStorage(AppSettings.Key.saveEveryNthFrame) private var saveEvery = AppSettings.Default.saveEveryNthFrame
    @AppStorage(AppSettings.Key.maxDurationMinutes) private var maxMinutes = AppSettings.Default.maxDurationMinutes

    @State private var cameras: [CameraInfo] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    procedure

                    if camera.isAuthorized {
                        configuration
                        controls
                        if capture.current != nil, let image = capture.liveImage {
                            LiveSensorPanel(image: image, block: capture.liveBlock, markers: capture.liveMarkers,
                                            now: capture.now, running: capture.isRunning)
                        }
                        if capture.current != nil { telemetry }
                        if let applied = capture.current?.settings { AppliedSettingsPanel(settings: applied) }
                        cameraInventory
                    } else {
                        Panel(title: "Permiso requerido", systemImage: "lock") {
                            Text("CosmoPix necesita acceso a la cámara para leer el sensor.")
                                .font(.subheadline)
                                .foregroundStyle(.white)
                            PermissionButton()
                        }
                    }
                }
                .padding()
            }
            .instrumentScreen()
            .navigationTitle("Captura")
            .onAppear { cameras = CameraInventory.discover() }
            .onChange(of: camera.status) { cameras = CameraInventory.discover() }
        }
    }

    // MARK: - Secciones

    private var procedure: some View {
        Panel(title: "Procedimiento", systemImage: "list.number") {
            Text("""
            1. Cubre completamente la cámara trasera (cinta opaca negra o tapa).
            2. Coloca el iPhone boca abajo en un lugar estable y oscuro.
            3. Inicia la sesión y no salgas de la app: iOS detiene la cámara en segundo plano.
            """)
            .font(.subheadline)
            .foregroundStyle(.white)
        }
    }

    private var configuration: some View {
        Panel(title: "Configuración experimental", systemImage: "slider.horizontal.3") {
            LabeledContent("Exposición solicitada") {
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
            LabeledContent("Duración") {
                Picker("Duración", selection: $maxMinutes) {
                    Text("Sin límite").tag(0)
                    Text("5 min").tag(5)
                    Text("15 min").tag(15)
                    Text("30 min").tag(30)
                    Text("60 min").tag(60)
                    Text("3 h").tag(180)
                }
            }
            Text("Máximo estable medido en el iPhone 15 Pro Max: 0.5 s. Con exposiciones mayores el servicio de cámara de iOS se reinicia. Los primeros ~10 frames usan autoexposición mientras la cámara aplica el modo manual.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
        .foregroundStyle(Theme.secondaryText)
        .tint(Theme.accent)
        .disabled(capture.isRunning || capture.isBusy)
    }

    private var controls: some View {
        VStack(spacing: 8) {
            if capture.isRunning {
                Button {
                    Task { await capture.stop(reason: "Detenida por el usuario", thermalState: device.thermalLabel) }
                } label: {
                    Label("Detener sesión", systemImage: "stop.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.bad)
            } else {
                Button {
                    Task { await capture.start(config: currentConfig, detection: AppSettings.detectionParameters(), thermalState: device.thermalLabel, store: store) }
                } label: {
                    Label(capture.isBusy ? "Preparando…" : "Iniciar sesión de dark frames",
                          systemImage: "record.circle").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .foregroundStyle(.black)
                .disabled(capture.isBusy)
            }
            if case .failed(let message) = capture.phase {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.bad)
            }
        }
        .controlSize(.large)
    }

    private var telemetry: some View {
        Panel(title: capture.isRunning ? "Sesión en curso" : "Última sesión", systemImage: "waveform.path.ecg") {
            if capture.lightLeakSuspected {
                Label("Posible entrada de luz: revisa que la cámara esté bien tapada.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.warn)
            }
            if capture.exposureMismatch {
                Label("La exposición real no coincide con la configurada: la cámara no respeta el modo manual.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.warn)
            }
            MetricRow(label: "Tiempo", value: Duration.seconds(capture.isRunning ? capture.elapsed : (capture.current?.duration ?? 0))
                .formatted(.time(pattern: .hourMinuteSecond)))
            MetricRow(label: "Frames procesados", value: "\(capture.frames)")
            MetricRow(label: "Frames descartados", value: "\(capture.dropped)",
                      color: capture.dropped > 0 ? Theme.warn : .white)
            MetricRow(label: "Frames guardados (PNG)", value: "\(capture.saved)")
            MetricRow(label: "Frames analizados", value: "\(capture.analyzed)")
            MetricRow(label: "Eventos candidatos", value: capture.isRunning
                      ? "\(capture.candidates)"
                      : "\(capture.current?.detection?.candidateCount ?? capture.candidates)",
                      color: capture.candidates > 0 ? Theme.accent : .white)
            MetricRow(label: "Exposición real (EXIF)", value: capture.lastExposure?.exposureLabel ?? "—")
            MetricRow(label: "ISO real (EXIF)", value: capture.lastISO.map { String(format: "%.0f", $0) } ?? "—")
            MetricRow(label: "Luminancia media", value: String(format: "%.2f / 255", capture.lastMean),
                      color: capture.lightLeakSuspected ? Theme.warn : .white)
            MetricRow(label: "Luminancia máxima", value: String(format: "%.0f / 255", capture.lastMax))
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

    private var currentConfig: CaptureConfiguration {
        CaptureConfiguration(
            exposureSeconds: exposure,
            isoMode: CaptureConfiguration.ISOMode(rawValue: isoMode) ?? .maximum,
            saveEveryNthFrame: saveEvery,
            maxDurationMinutes: maxMinutes
        )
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
        Panel(title: running ? "Vista en vivo del sensor" : "Último frame del sensor", systemImage: "dot.viewfinder") {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .overlay {
                    GeometryReader { geo in
                        ForEach(markers) { marker in
                            let age = now.timeIntervalSince(marker.date)
                            Circle()
                                .stroke(Theme.accent, lineWidth: 2.5)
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
                Label("¡Nuevo evento candidato!", systemImage: "sparkle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
            Text("Cada punto es el píxel más brillante de un bloque de \(block)×\(block) del sensor, con el brillo multiplicado ×8. Los puntos fijos son píxeles calientes; un evento candidato aparece marcado con un círculo. Solo es para ver: no cambia la medición.")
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
        .environment(CameraAuthorization())
        .environment(CaptureController())
        .environment(SessionStore())
        .environment(DeviceMonitor())
        .preferredColorScheme(.dark)
}
