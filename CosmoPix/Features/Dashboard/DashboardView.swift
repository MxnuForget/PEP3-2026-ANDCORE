//
//  DashboardView.swift
//  CosmoPix
//
//  Pantalla 1: resumen del estado del dispositivo y de la actividad.
//  Todos los valores son lecturas reales; nada es decorativo.
//

import AVFoundation
import SwiftUI

struct DashboardView: View {
    @Environment(CameraAuthorization.self) private var camera
    @Environment(DeviceMonitor.self) private var device
    @Environment(CaptureController.self) private var capture
    @Environment(SessionStore.self) private var store
    @State private var cameras: [CameraInfo] = []
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    header

                    Panel(title: "Estado del dispositivo", systemImage: "iphone") {
                        MetricRow(label: "Estado térmico", value: device.thermalLabel, color: thermalColor)
                        MetricRow(label: "Batería", value: device.batteryLabel)
                        MetricRow(label: "Almacenamiento libre", value: device.storageLabel)
                    }

                    Panel(title: "Sensor", systemImage: "camera.aperture") {
                        MetricRow(label: "Permiso de cámara", value: camera.label,
                                  color: camera.isAuthorized ? Theme.ok : Theme.warn)
                        MetricRow(label: "Cámaras detectadas",
                                  value: cameras.isEmpty ? "Ninguna" : "\(cameras.count)")
                        if cameras.isEmpty {
                            Text("En el simulador no hay cámaras. Las pruebas reales se hacen en el iPhone 15 Pro Max.")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        PermissionButton()
                    }

                    Panel(title: "Actividad experimental", systemImage: "waveform.path.ecg") {
                        MetricRow(label: "Captura", value: capture.isRunning ? "EN CURSO" : "Detenida",
                                  color: capture.isRunning ? Theme.ok : .white)
                        MetricRow(label: "Sesiones registradas", value: "\(store.sessions.count)")
                        MetricRow(label: "Frames procesados", value: "\(store.totalFrames)")
                        MetricRow(label: "Eventos candidatos", value: "\(store.totalCandidates)")
                        MetricRow(label: "Candidatos con traza", value: "\(store.totalTracks)")
                        Text("Candidatos = grupos de píxeles brillantes que no son píxeles calientes. No son detecciones confirmadas de partículas.")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                .padding()
            }
            .instrumentScreen()
            .navigationTitle("CosmoPix")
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
            .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
                device.refresh()
            }
            .refreshable {
                device.refresh()
                camera.refresh()
                cameras = CameraInventory.discover()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("ANDCORE · Observatorio experimental")
                .font(.caption.weight(.semibold))
                .tracking(1.5)
                .foregroundStyle(Theme.accent)
            Text("Detección de eventos candidatos en el sensor CMOS")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var thermalColor: Color {
        switch device.thermalState {
        case .nominal: Theme.ok
        case .fair: .yellow
        case .serious: Theme.warn
        default: Theme.bad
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
            Button("Solicitar acceso a la cámara", systemImage: "camera") {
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
        .preferredColorScheme(.dark)
}
