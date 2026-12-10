//
//  ContentView.swift
//  CosmoPix
//
//  Created by Emanuel  on 1/12/26.
//
//  Navegación raíz: 5 pestañas. Ajustes (pantalla 6) se abre desde el Dashboard
//  para no caer en el menú "Más" que iOS crea con 6 pestañas.
//

import SwiftUI

struct ContentView: View {
    @Environment(CameraAuthorization.self) private var camera
    @Environment(DeviceMonitor.self) private var device
    @Environment(CaptureController.self) private var capture
    @Environment(SessionStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("Inicio", systemImage: "sparkles") { DashboardView() }
            Tab("Observar", systemImage: "dot.radiowaves.left.and.right") { CaptureView() }
            Tab("Eventos", systemImage: "bolt.fill") { DetectionView() }
            Tab("Números", systemImage: "chart.bar.fill") { AnalysisView() }
            Tab("Historial", systemImage: "clock.fill") { HistoryView() }
        }
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
        .task { await AutoTest.runIfRequested(camera: camera, capture: capture, store: store) }
        .onChange(of: scenePhase) { _, phase in
            // El usuario pudo cambiar el permiso en Ajustes del sistema.
            if phase == .active {
                camera.refresh()
                device.refresh()
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(CameraAuthorization())
        .environment(DeviceMonitor())
        .environment(CaptureController())
        .environment(SessionStore())
        .environment(PiUploader())
}
