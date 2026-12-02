//
//  SettingsView.swift
//  CosmoPix
//
//  Pantalla 6: parámetros persistentes de detección y almacenamiento,
//  y las limitaciones del método, siempre visibles para el usuario.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettings.Key.sigmaThreshold) private var sigma = AppSettings.Default.sigmaThreshold
    @AppStorage(AppSettings.Key.absoluteThreshold) private var absolute = AppSettings.Default.absoluteThreshold
    @AppStorage(AppSettings.Key.minClusterPixels) private var minCluster = AppSettings.Default.minClusterPixels
    @AppStorage(AppSettings.Key.saveCandidateFrames) private var saveFrames = AppSettings.Default.saveCandidateFrames

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $absolute, in: 15...120, step: 5) {
                        MetricRow(label: "Umbral absoluto", value: String(format: "%.0f / 255", absolute))
                    }
                    Stepper(value: $sigma, in: 3...10, step: 0.5) {
                        MetricRow(label: "Umbral (k·σ)", value: String(format: "%.1f σ", sigma))
                    }
                    Stepper(value: $minCluster, in: 1...20) {
                        MetricRow(label: "Agrupación mínima", value: "\(minCluster) px")
                    }
                } header: {
                    Text("Detección")
                } footer: {
                    Text("Un píxel es semilla de un candidato si supera el umbral absoluto y también la media del frame más k·σ. Calibrado con datos reales (0.5 s, ISO máx.): con umbral 30 y el mapa de píxeles calientes, el ruido casi no produce candidatos. Un umbral más alto da menos falsos positivos y también menos eventos.")
                }

                Section("Datos") {
                    Toggle("Guardar frame de cada candidato", isOn: $saveFrames)
                }

                Section("Limitaciones del método") {
                    Text("iOS no da acceso al sensor sin procesar en modo video: el procesador de imagen (ISP) aplica reducción de ruido y otros ajustes que pueden alterar las señales débiles.")
                    Text("Un píxel brillante no es un muón. Puede ser ruido térmico, un píxel defectuoso o un artefacto. CosmoPix registra eventos candidatos, no detecciones confirmadas.")
                    Text("La validación requiere calibración (mapa de píxeles calientes) y comparación estadística entre sesiones.")
                }
                .font(.footnote)

                Section("Acerca de") {
                    MetricRow(label: "Versión", value: Bundle.main.versionLabel)
                    MetricRow(label: "Proyecto", value: "ANDCORE")
                }
            }
            .navigationTitle("Ajustes")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

extension Bundle {
    var versionLabel: String {
        let v = infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(v) (\(b))"
    }
}

#Preview {
    SettingsView()
}
