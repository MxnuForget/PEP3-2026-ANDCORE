//
//  Theme.swift
//  CosmoPix
//
//  Identidad visual tipo instrumento de laboratorio: fondo oscuro,
//  paneles con borde tenue y valores numéricos en fuente monoespaciada.
//

import SwiftUI

enum Theme {
    static let background = Color(red: 0.03, green: 0.05, blue: 0.08)
    static let panel = Color(red: 0.07, green: 0.10, blue: 0.14)
    static let accent = Color(red: 0.30, green: 0.85, blue: 0.95)
    static let ok = Color(red: 0.35, green: 0.90, blue: 0.55)
    static let warn = Color.orange
    static let bad = Color(red: 1.0, green: 0.35, blue: 0.35)
    static let secondaryText = Color.white.opacity(0.6)
}

/// Panel con título en mayúsculas, usado en todas las pantallas.
struct Panel<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title.uppercased(), systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .tracking(1.2)
                .foregroundStyle(Theme.accent)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.accent.opacity(0.15)))
    }
}

/// Fila etiqueta / valor con el valor en monoespaciado.
struct MetricRow: View {
    let label: String
    let value: String
    var color: Color = .white

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(Theme.secondaryText)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(color)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

/// Estado honesto para un módulo que aún no está implementado.
struct PendingModuleView: View {
    let title: String
    let systemImage: String
    let priority: String
    let detail: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text("Pendiente — \(priority)\n\(detail)")
        }
        .foregroundStyle(.white)
    }
}

extension View {
    /// Fondo y estilo comunes de las pantallas principales.
    func instrumentScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
    }
}
