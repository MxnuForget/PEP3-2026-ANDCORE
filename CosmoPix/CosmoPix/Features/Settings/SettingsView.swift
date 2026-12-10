//
//  SettingsView.swift
//  CosmoPix
//
//  Pantalla 6: modo de la interfaz (sencillo o científico), envío de datos a la
//  Raspberry Pi, parámetros de detección y las limitaciones del método.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(PiUploader.self) private var uploader
    @AppStorage(InterfaceMode.scientificKey) private var scientific = false
    @AppStorage(PiUploader.Key.enabled) private var piEnabled = false
    @AppStorage(PiUploader.Key.address) private var piAddress = ""
    @AppStorage(AppSettings.Key.sigmaThreshold) private var sigma = AppSettings.Default.sigmaThreshold
    @AppStorage(AppSettings.Key.absoluteThreshold) private var absolute = AppSettings.Default.absoluteThreshold
    @AppStorage(AppSettings.Key.minClusterPixels) private var minCluster = AppSettings.Default.minClusterPixels
    @AppStorage(AppSettings.Key.saveCandidateFrames) private var saveFrames = AppSettings.Default.saveCandidateFrames
    @State private var pingResult: Bool?
    @State private var pinging = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: $scientific) {
                        Label("Modo científico", systemImage: "atom")
                    }
                    .tint(Theme.magenta)
                } footer: {
                    Text(scientific
                         ? "Se muestran todos los datos técnicos: parámetros de la cámara, pruebas estadísticas completas y valores de cada frame."
                         : "Modo sencillo: la app muestra lo esencial, pensado para quien no conoce los rayos cósmicos. Actívalo para ver todos los detalles técnicos.")
                }

                Section {
                    Toggle(isOn: $piEnabled) {
                        Label("Enviar datos a la Raspberry Pi", systemImage: "server.rack")
                    }
                    .tint(Theme.ok)
                    if piEnabled {
                        TextField("IP de la Pi, p. ej. 192.168.1.50", text: $piAddress)
                            .keyboardType(.numbersAndPunctuation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button {
                            Task {
                                pinging = true
                                pingResult = await uploader.ping()
                                pinging = false
                                uploader.syncNow()
                            }
                        } label: {
                            HStack {
                                Label("Probar conexión", systemImage: "antenna.radiowaves.left.and.right")
                                Spacer()
                                if pinging { ProgressView() }
                                else if let pingResult {
                                    Image(systemName: pingResult ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .foregroundStyle(pingResult ? Theme.ok : Theme.bad)
                                }
                            }
                        }
                        MetricRow(label: "Archivos enviados", value: "\(uploader.filesSent)")
                        if let last = uploader.lastSync {
                            MetricRow(label: "Última sincronización", value: last.formatted(date: .omitted, time: .shortened))
                        }
                        if scientific {
                            Button("Volver a enviar todo", systemImage: "arrow.clockwise", role: .destructive) {
                                uploader.resendEverything()
                            }
                        }
                    }
                } header: {
                    Text("Raspberry Pi")
                } footer: {
                    Text("Cada minuto, la app envía por Wi-Fi las sesiones nuevas a la Pi, también mientras observa. En la Pi debe estar corriendo cosmopix_receiver.py. Los datos siguen guardados en el iPhone.")
                }
                .onChange(of: piEnabled) { uploader.syncNow() }

                if scientific {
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
                        Toggle("Guardar frame de cada candidato", isOn: $saveFrames)
                    } header: {
                        Text("Detección")
                    } footer: {
                        Text("Un píxel es semilla de un candidato si supera el umbral absoluto y también la media del frame más k·σ. Calibrado con datos reales (0.5 s, ISO máx.): con umbral 30 y el mapa de píxeles calientes, el ruido casi no produce candidatos.")
                    }
                }

                Section("Límites del método") {
                    Label("Un destello no siempre es una partícula: también puede ser ruido del sensor o radiactividad natural. Por eso hablamos de «candidatos».", systemImage: "exclamationmark.bubble")
                    Label("iOS procesa la imagen antes de entregarla (no es el sensor «en bruto»), y eso puede borrar señales muy débiles.", systemImage: "cpu")
                    Label("Para separar señal de ruido comparamos muchas sesiones con estadística.", systemImage: "chart.bar")
                }
                .font(.footnote)

                Section("Acerca de") {
                    MetricRow(label: "Versión", value: Bundle.main.versionLabel)
                    MetricRow(label: "Proyecto", value: "ANDCORE · ORION X")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.spaceTop.ignoresSafeArea())
            .navigationTitle("Ajustes")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") {
                        uploader.syncNow()
                        dismiss()
                    }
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
        .environment(PiUploader())
}
