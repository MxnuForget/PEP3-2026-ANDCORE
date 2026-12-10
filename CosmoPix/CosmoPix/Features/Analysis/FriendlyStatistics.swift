//
//  FriendlyStatistics.swift
//  CosmoPix
//
//  La estadística explicada para el público y para la defensa:
//  - Resumen en palabras simples (cuántos por hora).
//  - Calculadora de proyecciones con la distribución de Poisson.
//  - Cada fórmula que usa la app, con los valores de la sesión reemplazados.
//  - Fuentes de error: estadístico (Poisson) y sistemáticos (radiactividad, ruido…).
//

import Charts
import SwiftUI

// MARK: - Resumen

struct FriendlySummaryPanel: View {
    let analysis: SessionAnalysis

    var body: some View {
        let r = analysis.rate
        let ci = r.interval
        let perHour = r.perMinute * 60
        VStack(spacing: 14) {
            Text("En esta sesión llegaron")
                .font(.headline)
                .foregroundStyle(Theme.secondaryText)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(String(format: "%.1f", perHour))
                    .font(.system(size: 64, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.cosmicGradient)
                Text("destellos\npor hora")
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            RangeBar(lower: ci.lower * 60, value: perHour, upper: ci.upper * 60)
                .frame(height: 54)
            Text(LocalizedStringKey(String(format: "Con un 95 %% de confianza, la tasa real está entre **%.1f** y **%.1f** por hora.", ci.lower * 60, ci.upper * 60)))
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
            HStack(spacing: 10) {
                StatusChip(text: "\(r.count) destellos", systemImage: "sparkles", tint: Theme.cyan)
                StatusChip(text: Duration.seconds(r.exposedSeconds).formatted(.time(pattern: .hourMinute)) + " h observando",
                           systemImage: "clock", tint: Theme.violet)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .cardBackground(tint: Theme.magenta)
    }
}

/// Barra horizontal con el intervalo de confianza y el valor medido.
private struct RangeBar: View {
    let lower: Double
    let value: Double
    let upper: Double

    var body: some View {
        GeometryReader { geo in
            let maxX = max(upper * 1.15, 1)
            let x = { (v: Double) in CGFloat(v / maxX) * geo.size.width }
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.08)).frame(height: 10)
                Capsule().fill(Theme.auroraGradient)
                    .frame(width: max(4, x(upper) - x(lower)), height: 10)
                    .offset(x: x(lower))
                Circle().fill(.white).frame(width: 18, height: 18)
                    .shadow(color: Theme.magenta, radius: 6)
                    .offset(x: x(value) - 9)
                Text(String(format: "%.1f", lower)).font(.caption2).foregroundStyle(Theme.secondaryText)
                    .offset(x: x(lower) - 8, y: 20)
                Text(String(format: "%.1f", upper)).font(.caption2).foregroundStyle(Theme.secondaryText)
                    .offset(x: x(upper) - 8, y: 20)
            }
            .frame(maxHeight: .infinity)
        }
    }
}

// MARK: - Proyecciones

struct PredictionPanel: View {
    let analysis: SessionAnalysis
    @State private var minutes = 60.0
    @State private var atLeast = 5

    var body: some View {
        let lambdaPerMinute = analysis.rate.perMinute
        let mu = lambdaPerMinute * minutes
        let pAtLeast = 1 - PoissonStatistics.cdf(atLeast - 1, lambda: mu)
        let pNone = PoissonStatistics.pmf(0, lambda: mu)

        Panel(title: "¿Qué podemos predecir?", systemImage: "wand.and.stars", tint: Theme.amber) {
            Text("Si observamos durante…")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
            HStack {
                Text(Self.duration(minutes))
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                Spacer()
            }
            Slider(value: $minutes, in: 10...480, step: 10)
                .tint(Theme.amber)

            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    StatTile(value: String(format: "%.1f", mu), label: "destellos esperados (μ)",
                             systemImage: "sparkles", tint: Theme.cyan)
                    StatTile(value: Self.percent(1 - pNone), label: "de ver al menos uno",
                             systemImage: "checkmark.seal.fill", tint: Theme.ok)
                }
            }

            Stepper(value: $atLeast, in: 1...50) {
                HStack {
                    Text("Probabilidad de ver **\(atLeast) o más**")
                        .foregroundStyle(.white)
                    Spacer()
                    Text(Self.percent(pAtLeast))
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(Theme.amber)
                }
            }

            PoissonBars(mu: mu, highlightFrom: atLeast)
                .frame(height: 150)

            FormulaBox(lines: [
                "μ = λ · t = \(Self.num(lambdaPerMinute, 4)) /min × \(Int(minutes)) min = \(Self.num(mu, 2))",
                "P(X ≥ \(atLeast)) = 1 − Σₖ₌₀^\(atLeast - 1) e^(−μ) μᵏ / k!",
                "P(X ≥ \(atLeast)) = \(Self.num(pAtLeast, 4))  →  \(Self.percent(pAtLeast))",
            ])
        }
    }

    static func duration(_ minutes: Double) -> String {
        let m = Int(minutes)
        return m < 60 ? "\(m) minutos" : (m % 60 == 0 ? "\(m / 60) hora\(m == 60 ? "" : "s")" : "\(m / 60) h \(m % 60) min")
    }

    static func percent(_ p: Double) -> String {
        if p > 0.999 { return "> 99.9 %" }
        if p < 0.001 { return "< 0.1 %" }
        return String(format: "%.1f %%", p * 100)
    }

    static func num(_ v: Double, _ digits: Int) -> String { String(format: "%.\(digits)f", v) }
}

/// Distribución de Poisson P(X = k) para el μ elegido, resaltando k ≥ umbral.
private struct PoissonBars: View {
    let mu: Double
    let highlightFrom: Int

    var body: some View {
        let upper = max(6, Int((mu + 4 * mu.squareRoot()).rounded(.up)))
        let rows = (0...upper).map { (k: $0, p: PoissonStatistics.pmf($0, lambda: mu)) }
        Chart(rows, id: \.k) { row in
            BarMark(x: .value("k", row.k), y: .value("P", row.p))
                .foregroundStyle(row.k >= highlightFrom ? Theme.amber : Theme.violet.opacity(0.6))
        }
        .chartXAxisLabel("destellos (k)")
        .chartYAxisLabel("probabilidad")
    }
}

// MARK: - Fórmulas

struct FormulasPanel: View {
    let analysis: SessionAnalysis

    var body: some View {
        let r = analysis.rate
        let k = r.count
        let tMin = r.exposedSeconds / 60
        let ci = PoissonStatistics.confidenceInterval(count: k)
        Panel(title: "¿Cómo lo calculamos?", systemImage: "function", tint: Theme.violet) {
            Text("Los rayos cósmicos llegan al azar, de uno en uno y sin ponerse de acuerdo. Ese tipo de conteo sigue la **distribución de Poisson**, la misma que se usa para contar llamadas a una central o desintegraciones radiactivas.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))

            FormulaStep(number: 1, title: "Tasa de llegada (λ)",
                        explanation: "Cuántos destellos por minuto: los que contamos entre el tiempo que observamos.",
                        lines: ["λ = k / T",
                                "λ = \(k) / \(PredictionPanel.num(tMin, 1)) min = \(PredictionPanel.num(r.perMinute, 4)) /min",
                                "λ = \(PredictionPanel.num(r.perMinute * 60, 2)) por hora"])

            FormulaStep(number: 2, title: "Distribución de Poisson",
                        explanation: "La probabilidad de ver exactamente k destellos cuando esperamos μ.",
                        lines: ["P(X = k) = e^(−μ) · μᵏ / k!",
                                "con μ = λ · t   (t = tiempo de observación)"])

            FormulaStep(number: 3, title: "Proyección",
                        explanation: "La probabilidad de ver al menos k en el futuro es 1 menos la de ver menos de k.",
                        lines: ["P(X ≥ k) = 1 − Σᵢ₌₀^(k−1) P(X = i)",
                                projectionExample])

            FormulaStep(number: 4, title: "Intervalo de confianza 95 % (exacto)",
                        explanation: "Con pocos eventos no basta con ±√k: usamos el intervalo exacto de Garwood, que sale de la distribución χ².",
                        lines: ["μ_inf = ½ · χ²(0.025; 2k)",
                                "μ_sup = ½ · χ²(0.975; 2k + 2)",
                                "k = \(k):  μ ∈ [\(PredictionPanel.num(ci.lower, 2)), \(PredictionPanel.num(ci.upper, 2))] eventos",
                                "÷ T  →  [\(PredictionPanel.num(ci.lower / tMin * 60, 1)), \(PredictionPanel.num(ci.upper / tMin * 60, 1))] por hora"])

            if let d = analysis.dispersion {
                FormulaStep(number: 5, title: "¿Es realmente Poisson? (prueba de dispersión)",
                            explanation: "En Poisson la varianza es igual a la media. Si D se parece a sus grados de libertad, los datos son compatibles.",
                            lines: ["D = Σ (xᵢ − x̄)² / x̄   ~ χ²(n − 1)",
                                    "x̄ = \(PredictionPanel.num(d.mean, 3)),  s² = \(PredictionPanel.num(d.variance, 3)),  s²/x̄ = \(PredictionPanel.num(d.ratio, 2))",
                                    "D = \(PredictionPanel.num(d.statistic, 2))  con \(d.degreesOfFreedom) gl  →  p = \(PoissonFitText.p(d.pValue))",
                                    d.pValue >= 0.05 ? "p ≥ 0.05: no se rechaza Poisson ✓" : "p < 0.05: se rechaza Poisson ✗"])
            }

            if let g = analysis.goodnessOfFit {
                FormulaStep(number: 6, title: "Bondad de ajuste χ²",
                            explanation: "Compara cuántos intervalos tuvieron 0, 1, 2… destellos con lo que predice Poisson.",
                            lines: ["χ² = Σ (Oᵢ − Eᵢ)² / Eᵢ",
                                    "χ² = \(PredictionPanel.num(g.statistic, 2))  con \(g.degreesOfFreedom) gl  →  p = \(PoissonFitText.p(g.pValue))"])
            } else {
                FormulaStep(number: 6, title: "Bondad de ajuste χ²",
                            explanation: "Necesita que cada grupo espere al menos 5 intervalos. Todavía no hay suficientes datos: por eso observamos más horas.",
                            lines: ["χ² = Σ (Oᵢ − Eᵢ)² / Eᵢ", "Pendiente: hacen falta más datos"])
            }
        }
    }

    private var projectionExample: String {
        let mu = analysis.rate.perMinute * 60
        let p = 1 - PoissonStatistics.cdf(4, lambda: mu)
        return "Próxima hora, μ = \(PredictionPanel.num(mu, 2)):  P(X ≥ 5) = \(PredictionPanel.percent(p))"
    }
}

enum PoissonFitText {
    static func p(_ value: Double) -> String { value < 0.001 ? "< 0.001" : String(format: "%.3f", value) }
}

private struct FormulaStep: View {
    let number: Int
    let title: String
    let explanation: String
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("\(number)")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(.black)
                    .frame(width: 26, height: 26)
                    .background(Theme.auroraGradient, in: Circle())
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
            }
            Text(explanation)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            FormulaBox(lines: lines)
        }
        .padding(.top, 6)
    }
}

/// Recuadro con fórmulas en fuente monoespaciada.
struct FormulaBox: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                Text(line)
                    .font(.system(index == 0 ? .callout : .footnote, design: .monospaced).weight(index == 0 ? .bold : .regular))
                    .foregroundStyle(index == 0 ? Theme.cyan : .white)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.cyan.opacity(0.25)))
    }
}

// MARK: - Margen de error

struct ErrorSourcesPanel: View {
    let analysis: SessionAnalysis

    var body: some View {
        let k = analysis.rate.count
        let relative = k > 0 ? 1 / Double(k).squareRoot() : 1
        Panel(title: "¿Cuánto nos podemos equivocar?", systemImage: "plusminus.circle.fill", tint: Theme.bad) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Error estadístico")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text("Contar pocos eventos da un resultado incierto. En Poisson el error relativo es 1/√k: con más eventos, el error baja.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                FormulaBox(lines: ["error relativo ≈ 1 / √k",
                                   "k = \(k)  →  ± \(String(format: "%.0f", relative * 100)) %",
                                   "Para bajar a ± 10 % necesitamos k = 100 destellos"])
            }

            Text("Errores sistemáticos")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .padding(.top, 4)
            ErrorSource(icon: "atom", tint: Theme.amber, title: "Radiactividad natural",
                        text: "El radón del aire y el potasio-40 de las paredes, el suelo y el propio teléfono emiten rayos gamma que también encienden píxeles. No vienen del espacio.",
                        fix: "Medirla aparte: comparar sesiones con y sin blindaje (por ejemplo, plomo o ladrillo).")
            ErrorSource(icon: "thermometer.sun.fill", tint: Theme.bad, title: "Ruido térmico",
                        text: "Un sensor caliente genera destellos falsos.",
                        fix: "Umbral de brillo alto (≥ 30 y media + 5σ) y registrar la temperatura de cada sesión.")
            ErrorSource(icon: "square.grid.3x3.fill", tint: .gray, title: "Píxeles defectuosos",
                        text: "Algunos píxeles se encienden siempre en el mismo lugar.",
                        fix: "Mapa de píxeles calientes: se descartan automáticamente (\(analysis.hotPixelEvents) en esta sesión).")
            ErrorSource(icon: "cpu.fill", tint: Theme.violet, title: "Procesamiento de iOS",
                        text: "iOS limpia la imagen antes de entregarla y puede borrar destellos débiles.",
                        fix: "Desactivamos HDR y estabilización; la tasa real podría ser algo mayor que la medida.")
            ErrorSource(icon: "lightbulb.fill", tint: Theme.cyan, title: "Fugas de luz",
                        text: "Si entra luz, todo el sensor se ilumina.",
                        fix: "Cinta negra, teléfono boca abajo y alerta automática si el fondo sube.")
        }
    }
}

private struct ErrorSource: View {
    let icon: String
    let tint: Color
    let title: String
    let text: String
    let fix: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(systemImage: icon, tint: tint, size: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                Text(text).font(.footnote).foregroundStyle(.white.opacity(0.8))
                Label(fix, systemImage: "checkmark.shield.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.ok)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
