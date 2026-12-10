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
            ScrollView {
                VStack(spacing: 12) {
                    if store.sessions.isEmpty {
                        PendingModuleView(title: "Sin observaciones todavía", systemImage: "clock.fill",
                                          priority: "Aquí quedará cada noche de observación",
                                          detail: "Empieza una desde la pestaña Observar.")
                    } else {
                        ForEach(store.sessions) { session in
                            NavigationLink(value: session) { SessionRow(session: session) }
                                .buttonStyle(.plain)
                        }
                        FunFact(text: "Todos los datos también están en la app Archivos → En mi iPhone → CosmoPix → Sessions, y se envían a la Raspberry Pi si está activada.",
                                systemImage: "folder.fill", tint: Theme.cyan)
                    }
                }
                .padding()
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
        let count = session.detection?.candidateCount ?? 0
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(session.startDate.formatted(.dateTime.day()))
                    .font(.title2.weight(.heavy))
                Text(session.startDate.formatted(.dateTime.month(.abbreviated)).uppercased())
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(.white)
            .frame(width: 54, height: 54)
            .background(Theme.gradient(Theme.violet), in: RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 4) {
                Text(session.startDate.formatted(date: .omitted, time: .shortened) + " · " + session.durationLabel)
                    .font(.headline)
                    .foregroundStyle(.white)
                HStack(spacing: 6) {
                    Label("\(count)", systemImage: "sparkles")
                        .foregroundStyle(count > 0 ? Theme.cyan : Theme.secondaryText)
                    if let tracks = session.detection?.trackCount, tracks > 0 {
                        Label("\(tracks)", systemImage: "bolt.fill").foregroundStyle(Theme.magenta)
                    }
                    Text("· \(DashboardView.compact(session.frameCount)) fotos")
                        .foregroundStyle(Theme.secondaryText)
                }
                .font(.caption.weight(.semibold))
                if !session.isComplete {
                    Text("INCOMPLETA")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Theme.warn)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
        }
        .padding(12)
        .cardBackground(tint: count > 0 ? Theme.cyan : Theme.violet, radius: 18)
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
