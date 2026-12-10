//
//  Theme.swift
//  CosmoPix
//
//  Identidad visual "cósmica": fondo de espacio profundo con estrellas,
//  colores vivos (cian, magenta, violeta, ámbar) y tarjetas grandes y claras,
//  pensadas para que cualquier persona entienda la app de un vistazo.
//

import SwiftUI

enum Theme {
    // Fondo
    static let spaceTop = Color(red: 0.09, green: 0.04, blue: 0.22)
    static let spaceBottom = Color(red: 0.01, green: 0.01, blue: 0.05)
    static let background = spaceBottom
    static let panel = Color(red: 0.11, green: 0.08, blue: 0.24).opacity(0.78)

    // Colores principales
    static let cyan = Color(red: 0.22, green: 0.88, blue: 1.00)
    static let magenta = Color(red: 1.00, green: 0.31, blue: 0.85)
    static let violet = Color(red: 0.55, green: 0.36, blue: 0.96)
    static let amber = Color(red: 1.00, green: 0.71, blue: 0.28)

    static let accent = cyan
    static let ok = Color(red: 0.24, green: 0.96, blue: 0.63)
    static let warn = amber
    static let bad = Color(red: 1.00, green: 0.35, blue: 0.43)
    static let secondaryText = Color.white.opacity(0.65)

    static let cosmicGradient = LinearGradient(colors: [violet, magenta, amber],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)
    static let auroraGradient = LinearGradient(colors: [cyan, violet],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)

    static func gradient(_ color: Color) -> LinearGradient {
        LinearGradient(colors: [color, color.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Tarjetas

/// Tarjeta con título e ícono de color, usada en todas las pantallas.
struct Panel<Content: View>: View {
    let title: String
    let systemImage: String
    var tint: Color = Theme.accent
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                IconBadge(systemImage: systemImage, tint: tint, size: 30)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .cardBackground(tint: tint)
    }
}

/// Ícono dentro de un círculo con degradado.
struct IconBadge: View {
    let systemImage: String
    var tint: Color = Theme.accent
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Theme.gradient(tint), in: Circle())
            .shadow(color: tint.opacity(0.5), radius: 6)
    }
}

/// Número grande con su etiqueta, para los datos principales.
struct StatTile: View {
    let value: String
    let label: String
    let systemImage: String
    var tint: Color = Theme.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cardBackground(tint: tint)
    }
}

/// Pastilla pequeña de estado (temperatura, batería…).
struct StatusChip: View {
    let text: String
    let systemImage: String
    var tint: Color = Theme.accent

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tint.opacity(0.14), in: Capsule())
            .overlay(Capsule().stroke(tint.opacity(0.35)))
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
                .font(.system(.subheadline, design: .rounded).weight(.semibold).monospacedDigit())
                .foregroundStyle(color)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

/// Pantalla vacía con un mensaje amable.
struct PendingModuleView: View {
    let title: String
    let systemImage: String
    let priority: String
    let detail: String

    var body: some View {
        VStack(spacing: 14) {
            IconBadge(systemImage: systemImage, tint: Theme.violet, size: 72)
            Text(title).font(.title3.weight(.bold)).foregroundStyle(.white)
            Text(priority).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.cyan)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .cardBackground(tint: Theme.violet)
    }
}

/// Bloque "¿Sabías que…?" para explicar algo en una o dos frases.
struct FunFact: View {
    let text: String
    var systemImage = "lightbulb.fill"
    var tint: Color = Theme.amber

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage).foregroundStyle(tint)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
    }
}

extension View {
    /// Fondo translúcido con borde de color de las tarjetas.
    func cardBackground(tint: Color = Theme.accent, radius: CGFloat = 20) -> some View {
        self
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: radius))
            .overlay(
                RoundedRectangle(cornerRadius: radius)
                    .stroke(LinearGradient(colors: [tint.opacity(0.55), tint.opacity(0.08)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            )
    }

    /// Fondo de espacio profundo con estrellas de todas las pantallas.
    func instrumentScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background { SpaceBackground() }
    }
}

// MARK: - Fondo con estrellas

/// Cielo con estrellas que titilan y, de vez en cuando, una "lluvia" que cruza la pantalla.
/// Mientras se captura queda quieto: la animación calienta el teléfono y el calor aumenta el ruido del sensor.
struct SpaceBackground: View {
    @Environment(CaptureController.self) private var capture

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.spaceTop, Theme.spaceBottom], startPoint: .top, endPoint: .bottom)
            if capture.isRunning {
                StarField(time: 0)
            } else {
                TimelineView(.animation(minimumInterval: 1 / 20)) { context in
                    StarField(time: context.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct StarField: View {
    let time: Double

    private struct Star { let x, y, size, phase: Double }

    private static let stars: [Star] = {
        var generator = SeededGenerator(seed: 7)
        return (0..<90).map { _ in
            Star(x: .random(in: 0...1, using: &generator), y: .random(in: 0...1, using: &generator),
                 size: .random(in: 0.6...2.2, using: &generator), phase: .random(in: 0...6.28, using: &generator))
        }
    }()

    var body: some View {
        Canvas { ctx, size in
            for s in Self.stars {
                let twinkle = 0.45 + 0.55 * (0.5 + 0.5 * sin(time * 1.3 + s.phase))
                let rect = CGRect(x: s.x * size.width, y: s.y * size.height, width: s.size, height: s.size)
                ctx.fill(Path(ellipseIn: rect), with: .color(.white.opacity(twinkle * 0.8)))
            }
            // Un rayo cósmico cada ~6 s: una estela diagonal que cruza el cielo.
            let period = 6.0
            let cycle = (time / period).rounded(.down)
            let progress = (time - cycle * period) / 1.1
            if time > 0, progress < 1 {
                var generator = SeededGenerator(seed: UInt64(cycle.magnitude))
                let startX = Double.random(in: 0.1...0.9, using: &generator) * size.width
                let dx = Double.random(in: -0.35...0.35, using: &generator) * size.width
                let head = CGPoint(x: startX + dx * progress, y: -20 + (size.height * 0.7) * progress)
                let tail = CGPoint(x: head.x - dx * 0.18, y: head.y - size.height * 0.12)
                var path = Path()
                path.move(to: tail)
                path.addLine(to: head)
                ctx.stroke(path, with: .linearGradient(Gradient(colors: [.clear, Theme.cyan.opacity(0.9 * (1 - progress))]),
                                                       startPoint: tail, endPoint: head),
                           lineWidth: 2)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Generador pseudoaleatorio con semilla: las estrellas quedan siempre en el mismo lugar.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

// MARK: - Modo de la interfaz

enum InterfaceMode {
    /// false = modo sencillo (para el público); true = modo científico con todos los detalles.
    static let scientificKey = "ui.scientificMode"
}
