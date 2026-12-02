//
//  HistoryView.swift
//  CosmoPix
//
//  Pantalla 5: sesiones experimentales guardadas en el dispositivo.
//  Los archivos también están en la app Archivos → En mi iPhone → CosmoPix → Sessions.
//

import SwiftUI

struct HistoryView: View {
    @Environment(SessionStore.self) private var store

    var body: some View {
        NavigationStack {
            Group {
                if store.sessions.isEmpty {
                    ContentUnavailableView {
                        Label("Sin sesiones registradas", systemImage: "clock.arrow.circlepath")
                    } description: {
                        Text("Inicia una sesión de dark frames desde la pestaña Captura.")
                    }
                    .foregroundStyle(.white)
                } else {
                    List(store.sessions) { session in
                        NavigationLink(value: session) { SessionRow(session: session) }
                            .listRowBackground(Theme.panel)
                    }
                }
            }
            .instrumentScreen()
            .navigationTitle("Historial")
            .navigationDestination(for: ExperimentSession.self) { SessionDetailView(session: $0) }
            .refreshable { store.reload() }
            .onAppear { store.reload() }
        }
    }
}

private struct SessionRow: View {
    let session: ExperimentSession

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(session.startDate.formatted(date: .abbreviated, time: .shortened))
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                if !session.isComplete {
                    Text("INCOMPLETA")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Theme.warn)
                }
            }
            Text("\(session.frameCount) frames · \(session.settings.exposureSeconds.exposureLabel) · ISO \(Int(session.settings.iso)) · \(session.durationLabel)")
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Theme.secondaryText)
        }
    }
}

struct SessionDetailView: View {
    let session: ExperimentSession

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Panel(title: "Sesión", systemImage: "clock") {
                    MetricRow(label: "Inicio", value: session.startDate.formatted(date: .numeric, time: .standard))
                    MetricRow(label: "Fin", value: session.endDate?.formatted(date: .numeric, time: .standard) ?? "Incompleta",
                              color: session.isComplete ? .white : Theme.warn)
                    MetricRow(label: "Duración", value: session.durationLabel)
                    MetricRow(label: "Motivo de fin", value: session.endReason ?? "—")
                    MetricRow(label: "Estado térmico", value: "\(session.thermalStateStart) → \(session.thermalStateEnd ?? "—")")
                }
                Panel(title: "Frames", systemImage: "square.stack.3d.up") {
                    MetricRow(label: "Procesados", value: "\(session.frameCount)")
                    MetricRow(label: "Descartados", value: "\(session.droppedFrameCount)")
                    MetricRow(label: "Guardados (PNG)", value: "\(session.savedFrameCount)  (1 de cada \(session.saveEveryNthFrame))")
                    MetricRow(label: "Luminancia media", value: String(format: "%.2f / 255", session.meanLuminance))
                    MetricRow(label: "Luminancia máxima", value: String(format: "%.0f / 255", session.maxLuminance))
                }
                AppliedSettingsPanel(settings: session.settings)
                Panel(title: "Dispositivo", systemImage: "iphone") {
                    MetricRow(label: "Modelo", value: session.deviceModel)
                    MetricRow(label: "iOS", value: session.systemVersion)
                    MetricRow(label: "CosmoPix", value: session.appVersion)
                    MetricRow(label: "Carpeta", value: session.directoryName)
                }
                ShareLink(item: SessionStore.csvURL(for: session)) {
                    Label("Exportar frames.csv", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(Theme.accent)
                .controlSize(.large)
            }
            .padding()
        }
        .instrumentScreen()
        .navigationTitle("Detalle")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension ExperimentSession {
    var durationLabel: String {
        guard let duration else { return "—" }
        return Duration.seconds(duration).formatted(.time(pattern: .hourMinuteSecond))
    }
}
