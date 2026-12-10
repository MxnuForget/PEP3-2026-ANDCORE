//
//  PiStatusCard.swift
//  CosmoPix
//
//  Estado del envío de datos a la Raspberry Pi, en una tarjeta pequeña.
//

import SwiftUI

struct PiStatusCard: View {
    @Environment(PiUploader.self) private var uploader
    @State private var showSettings = false

    var body: some View {
        Button { showSettings = true } label: {
            HStack(spacing: 12) {
                IconBadge(systemImage: "server.rack", tint: tint, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Raspberry Pi")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
            }
            .padding(14)
            .cardBackground(tint: tint)
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    private var tint: Color {
        switch uploader.status {
        case .disabled: .gray
        case .idle, .checking: Theme.ok
        case .uploading: Theme.cyan
        case .unreachable: Theme.warn
        }
    }

    private var detail: String {
        switch uploader.status {
        case .disabled:
            return "Desactivada. Tócala para configurar el envío de datos."
        case .checking:
            return "Conectando con \(uploader.address)…"
        case .uploading(let done, let total):
            return "Enviando datos: \(done) de \(total) archivos"
        case .unreachable(let message):
            return message
        case .idle:
            let when = uploader.lastSync.map { $0.formatted(.relative(presentation: .named)) } ?? "—"
            return "Al día · \(uploader.filesSent) archivos enviados · \(when)"
        }
    }
}
