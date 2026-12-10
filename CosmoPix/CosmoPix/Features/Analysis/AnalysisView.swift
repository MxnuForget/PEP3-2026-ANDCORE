//
//  AnalysisView.swift
//  CosmoPix
//
//  Pantalla 4: análisis estadístico de los eventos candidatos (Módulo 3).
//  - Tasa por minuto con intervalo de confianza exacto de Poisson.
//  - Conteos por intervalo y comparación con la distribución de Poisson.
//  - Distribuciones de pico, tamaño y alargamiento.
//  - Evolución del fondo del sensor.
//  - Comparación de tasas entre sesiones.
//

import Charts
import SwiftUI

struct AnalysisView: View {
    @Environment(SessionStore.self) private var store
    @State private var selectedID: UUID?
    @State private var binMinutes = 5.0
    @AppStorage(InterfaceMode.scientificKey) private var scientific = false
    @State private var analysis: SessionAnalysis?
    @State private var all: [SessionAnalysis] = []

    private var sessions: [ExperimentSession] { store.sessions.filter { $0.detection != nil && $0.isComplete } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if sessions.isEmpty {
                        PendingModuleView(
                            title: "Todavía no hay números",
                            systemImage: "chart.bar.fill",
                            priority: "La estadística está lista",
                            detail: "Cuando termine una observación, aquí verás cuántos destellos llegan por hora y qué podemos predecir."
                        )
                    } else {
                        selector
                        if let analysis {
                            FriendlySummaryPanel(analysis: analysis)
                            PredictionPanel(analysis: analysis)
                            CountsOverTimePanel(analysis: analysis)
                            FormulasPanel(analysis: analysis)
                            PoissonFitPanel(analysis: analysis)
                            ErrorSourcesPanel(analysis: analysis)
                            if scientific {
                                RateSummaryPanel(analysis: analysis)
                                EventDistributionsPanel(candidates: analysis.candidates)
                                BackgroundPanel(analysis: analysis)
                            }
                        }
                        if all.count > 1 { SessionComparisonPanel(analyses: all) }
                        if scientific { MethodNotesPanel() }
                    }
                }
                .padding()
            }
            .instrumentScreen()
            .navigationTitle("Números")
            .onAppear {
                store.reload()
                if selectedID == nil { selectedID = sessions.first?.id }
                reload()
            }
            .onChange(of: selectedID) { reload() }
            .onChange(of: binMinutes) { reload() }
        }
    }

    private var selector: some View {
        Panel(title: "Sesión", systemImage: "moon.stars.fill", tint: Theme.violet) {
            Picker("Sesión", selection: $selectedID) {
                ForEach(sessions) { s in
                    Text(s.startDate.formatted(date: .abbreviated, time: .shortened) + " · " + s.durationLabel)
                        .tag(Optional(s.id))
                }
            }
            .pickerStyle(.menu)
            .tint(Theme.accent)
            LabeledContent("Intervalo de conteo") {
                Picker("Intervalo", selection: $binMinutes) {
                    Text("30 s").tag(0.5)
                    Text("1 min").tag(1.0)
                    Text("2 min").tag(2.0)
                    Text("5 min").tag(5.0)
                    Text("10 min").tag(10.0)
                }
                .tint(Theme.accent)
            }
            .foregroundStyle(Theme.secondaryText)
        }
    }

    private func reload() {
        let selected = sessions.first { $0.id == selectedID }
        let list = sessions
        let bin = binMinutes * 60
        Task.detached(priority: .userInitiated) {
            let one = selected.flatMap { SessionAnalysis.load($0, binSeconds: bin) }
            let many = list.compactMap { SessionAnalysis.load($0, binSeconds: 60) }
            await MainActor.run {
                analysis = one
                all = many
            }
        }
    }
}

// MARK: - Paneles

private struct RateSummaryPanel: View {
    let analysis: SessionAnalysis

    var body: some View {
        let r = analysis.rate
        let ci = r.interval
        Panel(title: "Tasa de eventos candidatos", systemImage: "gauge.with.needle") {
            HStack(alignment: .firstTextBaseline) {
                Text(String(format: "%.2f", r.perMinute))
                    .font(.system(size: 40, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.accent)
                Text("por minuto")
                    .foregroundStyle(Theme.secondaryText)
            }
            MetricRow(label: "IC 95 % (Poisson exacto)", value: String(format: "%.2f – %.2f /min", ci.lower, ci.upper))
            MetricRow(label: "Candidatos (k)", value: "\(r.count)")
            MetricRow(label: "Exposición efectiva (T)", value: Duration.seconds(r.exposedSeconds)
                .formatted(.time(pattern: .hourMinuteSecond)))
            MetricRow(label: "Descartados (píxel caliente)", value: "\(analysis.hotPixelEvents)")
            Text("λ̂ = k / T. El intervalo de Garwood es exacto incluso con pocos eventos; con k = 0 solo da una cota superior.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
    }
}

private struct CountsOverTimePanel: View {
    let analysis: SessionAnalysis

    var body: some View {
        Panel(title: "Destellos a lo largo del tiempo", systemImage: "chart.bar.fill", tint: Theme.cyan) {
            if analysis.bins.isEmpty {
                Text("Ningún intervalo completo todavía.").foregroundStyle(Theme.secondaryText)
            } else {
                let mean = Double(analysis.binCounts.reduce(0, +)) / Double(analysis.bins.count)
                Chart {
                    ForEach(analysis.bins) { bin in
                        RectangleMark(xStart: .value("Minuto", bin.startMinute),
                                      xEnd: .value("Fin", bin.startMinute + analysis.binSeconds / 60 * 0.85),
                                      yStart: .value("Cero", 0), yEnd: .value("Candidatos", bin.count))
                            .foregroundStyle(Theme.accent)
                    }
                    RuleMark(y: .value("Media", mean))
                        .foregroundStyle(Theme.warn)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .annotation(position: .top, alignment: .trailing) {
                            Text(String(format: "media %.2f", mean)).font(.caption2).foregroundStyle(Theme.warn)
                        }
                }
                .chartXAxisLabel("minuto de la sesión")
                .chartYAxisLabel("destellos")
                .chartYScale(domain: 0...max(1, analysis.binCounts.max() ?? 0))
                .frame(height: 180)
                Text("\(analysis.bins.count) intervalos completos de \(Self.label(analysis.binSeconds))" +
                     (analysis.incompleteBins > 0 ? " (\(analysis.incompleteBins) incompleto(s) excluido(s))" : ""))
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
    }

    static func label(_ seconds: Double) -> String {
        seconds < 60 ? "\(Int(seconds)) s" : "\(Int(seconds / 60)) min"
    }
}

private struct PoissonFitPanel: View {
    let analysis: SessionAnalysis
    @AppStorage(InterfaceMode.scientificKey) private var scientific = false

    var body: some View {
        Panel(title: "¿Llegan al azar, como predice Poisson?", systemImage: "dice.fill", tint: Theme.magenta) {
            let dist = analysis.countDistribution
            if dist.isEmpty || analysis.rate.count == 0 {
                Text("Hace falta al menos un candidato para estimar λ y comparar con Poisson.")
                    .foregroundStyle(Theme.secondaryText)
            } else {
                Chart {
                    ForEach(dist, id: \.k) { row in
                        BarMark(x: .value("k", "\(row.k)"), y: .value("Observado", row.observed))
                            .foregroundStyle(by: .value("Serie", "Observado"))
                        PointMark(x: .value("k", "\(row.k)"), y: .value("Esperado", row.expected))
                            .foregroundStyle(by: .value("Serie", "Poisson(λ̂)"))
                            .symbolSize(60)
                    }
                }
                .chartForegroundStyleScale(["Observado": Theme.cyan, "Poisson(λ̂)": Theme.amber])
                .chartXAxisLabel("candidatos por intervalo (k)")
                .chartYAxisLabel("nº de intervalos")
                .frame(height: 180)

                if scientific {
                    if let d = analysis.dispersion {
                        MetricRow(label: "Media / varianza", value: String(format: "%.3f / %.3f", d.mean, d.variance))
                        MetricRow(label: "Índice de dispersión s²/x̄", value: String(format: "%.2f", d.ratio))
                        MetricRow(label: "D = Σ(x−x̄)²/x̄", value: String(format: "%.2f  (gl = %d)", d.statistic, d.degreesOfFreedom))
                        MetricRow(label: "Valor p (bilateral)", value: Self.p(d.pValue),
                                  color: d.pValue < 0.05 ? Theme.warn : Theme.ok)
                    }
                    if let g = analysis.goodnessOfFit {
                        MetricRow(label: "χ² de bondad de ajuste", value: String(format: "%.2f  (gl = %d)", g.statistic, g.degreesOfFreedom))
                        MetricRow(label: "Valor p", value: Self.p(g.pValue), color: g.pValue < 0.05 ? Theme.warn : Theme.ok)
                    } else {
                        Text("χ² de bondad de ajuste: no aplicable (se necesitan al menos 3 clases con frecuencia esperada ≥ 5; hacen falta más intervalos o más eventos).")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondaryText)
                    }
                }
                Text(verdict)
                    .font(.footnote)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var verdict: String {
        guard let d = analysis.dispersion else { return "" }
        var rejected: [String] = []
        if d.pValue < 0.05 { rejected.append(d.ratio > 1 ? "el índice de dispersión (sobredispersión)" : "el índice de dispersión (subdispersión)") }
        if let g = analysis.goodnessOfFit, g.pValue < 0.05 { rejected.append("la prueba χ² de bondad de ajuste") }
        if rejected.isEmpty {
            return "Sí: las barras (lo observado) se parecen a los puntos (lo que predice Poisson). Los destellos llegan al azar y de forma independiente, como se espera de los rayos cósmicos. Ojo: esto no prueba que sean muones, porque el ruido también llega al azar."
        }
        return "Con α = 0.05, " + rejected.joined(separator: " y ") + " rechaza el modelo de Poisson. Puede deberse a ráfagas de ruido, a cambios de temperatura o simplemente al azar (con α = 0.05, 1 de cada 20 sesiones Poisson se rechaza). Conviene repetir con una sesión más larga."
    }

    static func p(_ value: Double) -> String { value < 0.001 ? "< 0.001" : String(format: "%.3f", value) }
}

private struct EventDistributionsPanel: View {
    let candidates: [CandidateEvent]

    var body: some View {
        Panel(title: "Características de los candidatos", systemImage: "chart.dots.scatter") {
            if candidates.isEmpty {
                Text("Sin candidatos en esta sesión.").foregroundStyle(Theme.secondaryText)
            } else {
                Text("Pico (0–255)").font(.caption).foregroundStyle(Theme.secondaryText)
                histogram(candidates.map { Double($0.peak) }, binWidth: 20, label: "pico")
                Text("Tamaño (píxeles)").font(.caption).foregroundStyle(Theme.secondaryText)
                histogram(candidates.map { Double($0.pixelCount) }, binWidth: Self.width(for: candidates.map(\.pixelCount)), label: "píxeles")
                Chart(candidates) { e in
                    PointMark(x: .value("Píxeles", e.pixelCount), y: .value("Alargamiento", e.elongation))
                        .foregroundStyle(e.kind == .track ? Theme.warn : Theme.accent)
                }
                .chartXAxisLabel("píxeles")
                .chartYAxisLabel("alargamiento")
                .frame(height: 160)
                let tracks = candidates.filter { $0.kind == .track }.count
                MetricRow(label: "Puntuales / con traza", value: "\(candidates.count - tracks) / \(tracks)")
            }
        }
    }

    private func histogram(_ values: [Double], binWidth: Double, label: String) -> some View {
        let bins = Dictionary(grouping: values) { (($0 / binWidth).rounded(.down)) * binWidth }
            .map { (start: $0.key, count: $0.value.count) }
            .sorted { $0.start < $1.start }
        return Chart(bins, id: \.start) { b in
            RectangleMark(xStart: .value(label, b.start), xEnd: .value("fin", b.start + binWidth * 0.9),
                          yStart: .value("Cero", 0), yEnd: .value("Eventos", b.count))
                .foregroundStyle(Theme.accent)
        }
        .frame(height: 120)
    }

    static func width(for sizes: [Int]) -> Double {
        let m = sizes.max() ?? 1
        return m <= 20 ? 1 : Double(((m / 15) / 5 + 1) * 5)
    }
}

private struct BackgroundPanel: View {
    let analysis: SessionAnalysis

    var body: some View {
        Panel(title: "Fondo del sensor", systemImage: "waveform") {
            Chart(analysis.frames) { f in
                LineMark(x: .value("Minuto", f.t / 60), y: .value("Media", f.mean), series: .value("Serie", "Media"))
                    .foregroundStyle(by: .value("Serie", "Media"))
                LineMark(x: .value("Minuto", f.t / 60), y: .value("σ", f.sigma), series: .value("Serie", "σ"))
                    .foregroundStyle(by: .value("Serie", "σ"))
            }
            .chartForegroundStyleScale(["Media": Theme.accent, "σ": Theme.warn])
            .chartXAxisLabel("minuto")
            .frame(height: 150)
            Chart(analysis.frames) { f in
                LineMark(x: .value("Minuto", f.t / 60), y: .value("Máximo", f.max))
                    .foregroundStyle(Theme.ok)
            }
            .chartXAxisLabel("minuto")
            .chartYAxisLabel("máximo del frame")
            .frame(height: 120)
            let s = analysis.session
            MetricRow(label: "Estado térmico", value: "\(s.thermalStateStart) → \(s.thermalStateEnd ?? "—")")
            Text("Si la media o σ suben durante la sesión (calentamiento), el ruido puede producir más candidatos.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
    }
}

private struct SessionComparisonPanel: View {
    let analyses: [SessionAnalysis]

    var body: some View {
        Panel(title: "Comparación entre sesiones", systemImage: "chart.line.uptrend.xyaxis") {
            Chart(analyses, id: \.session.id) { a in
                let ci = a.rate.interval
                let name = a.session.startDate.formatted(.dateTime.day().month().hour().minute())
                RuleMark(x: .value("Sesión", name), yStart: .value("IC inf", ci.lower), yEnd: .value("IC sup", ci.upper))
                    .foregroundStyle(Theme.secondaryText)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                PointMark(x: .value("Sesión", name), y: .value("Tasa", a.rate.perMinute))
                    .foregroundStyle(Theme.accent)
            }
            .chartYAxisLabel("candidatos / min")
            .frame(height: 180)
            if let test = combinedTest {
                MetricRow(label: "Tasa combinada", value: String(format: "%.2f /min", test.pooled))
                MetricRow(label: "Homogeneidad χ² (gl = \(test.df))", value: String(format: "%.2f", test.statistic))
                MetricRow(label: "Valor p", value: PoissonFitPanel.p(test.p), color: test.p < 0.05 ? Theme.warn : Theme.ok)
                Text(test.p < 0.05
                     ? "Las tasas difieren más de lo esperable por azar: algo cambió entre sesiones (temperatura, posición, blindaje, ruido)."
                     : "Las tasas de las sesiones son compatibles entre sí.")
                    .font(.footnote)
                    .foregroundStyle(.white)
                if test.minExpected < 5 {
                    Text(String(format: "Atención: una sesión espera solo %.1f eventos (< 5); la aproximación χ² es poco fiable. Hacen falta sesiones más largas.", test.minExpected))
                        .font(.footnote)
                        .foregroundStyle(Theme.warn)
                }
            }
            Text("Barras: IC 95 % exacto. Sirve para comparar condiciones (orientación, blindaje, temperatura).")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    /// Prueba de homogeneidad de tasas de Poisson: χ² = Σ (kᵢ − λ̂·Tᵢ)² / (λ̂·Tᵢ), gl = n − 1.
    private var combinedTest: (pooled: Double, statistic: Double, df: Int, p: Double, minExpected: Double)? {
        let valid = analyses.filter { $0.rate.exposedSeconds > 0 }
        let k = valid.reduce(0) { $0 + $1.rate.count }
        let t = valid.reduce(0.0) { $0 + $1.rate.exposedSeconds }
        guard valid.count >= 2, k > 0, t > 0 else { return nil }
        let lambda = Double(k) / t
        let x2 = valid.reduce(0.0) { acc, a in
            let e = lambda * a.rate.exposedSeconds
            return acc + pow(Double(a.rate.count) - e, 2) / e
        }
        let df = valid.count - 1
        let minExpected = valid.map { lambda * $0.rate.exposedSeconds }.min() ?? 0
        return (lambda * 60, x2, df, 1 - PoissonStatistics.chiSquareCDF(x2, degreesOfFreedom: Double(df)), minExpected)
    }
}

private struct MethodNotesPanel: View {
    var body: some View {
        Panel(title: "Método estadístico", systemImage: "book") {
            Text("""
            • Los candidatos se modelan como un proceso de Poisson: eventos raros, independientes y con tasa constante.
            • Tasa λ̂ = k / T, con T = frames analizados × exposición. IC 95 % exacto de Garwood con la distribución χ².
            • Índice de dispersión: si los conteos por intervalo son Poisson, D = Σ(xᵢ − x̄)²/x̄ sigue una χ² con n − 1 grados de libertad.
            • Bondad de ajuste χ²: clases agrupadas hasta que la frecuencia esperada sea ≥ 5; se resta 1 grado de libertad por estimar λ.
            • Un ajuste compatible con Poisson no demuestra que los eventos sean muones: el ruido aleatorio también es Poisson. Para separar señal de ruido hay que comparar condiciones (p. ej. con blindaje o en distinta orientación).
            """)
            .font(.footnote)
            .foregroundStyle(.white)
        }
    }
}
