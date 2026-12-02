//
//  PoissonStatistics.swift
//  CosmoPix — Módulo 3: Event Analysis
//
//  Estadística para conteos de eventos raros e independientes (modelo de Poisson),
//  implementada sin dependencias:
//
//  - Función gamma incompleta regularizada P(a, x) (serie y fracción continua).
//  - Distribución χ²: función de distribución y cuantiles (bisección).
//  - Intervalo de confianza EXACTO (Garwood) para la media de Poisson:
//      inferior = ½·χ²(α/2; 2k),   superior = ½·χ²(1−α/2; 2k+2)
//  - Índice de dispersión D = Σ(xᵢ − x̄)² / x̄ ~ χ²(n−1) si los conteos son Poisson.
//  - Prueba χ² de bondad de ajuste, agrupando clases con frecuencia esperada < 5.
//

import Foundation

nonisolated enum PoissonStatistics {

    // MARK: - Distribución de Poisson

    /// P(X = k) con X ~ Poisson(λ), calculada en logaritmos para evitar desbordes.
    static func pmf(_ k: Int, lambda: Double) -> Double {
        guard k >= 0 else { return 0 }
        guard lambda > 0 else { return k == 0 ? 1 : 0 }
        return exp(Double(k) * log(lambda) - lambda - lgamma(Double(k) + 1))
    }

    /// P(X ≤ k).
    static func cdf(_ k: Int, lambda: Double) -> Double {
        guard k >= 0 else { return 0 }
        return 1 - regularizedGammaP(Double(k) + 1, lambda)
    }

    // MARK: - Intervalo de confianza exacto

    /// Intervalo para la media μ de un conteo observado k (nivel 1−α).
    static func confidenceInterval(count k: Int, level: Double = 0.95) -> (lower: Double, upper: Double) {
        let alpha = 1 - level
        let lower = k == 0 ? 0 : 0.5 * chiSquareQuantile(alpha / 2, degreesOfFreedom: Double(2 * k))
        let upper = 0.5 * chiSquareQuantile(1 - alpha / 2, degreesOfFreedom: Double(2 * k + 2))
        return (lower, upper)
    }

    // MARK: - Índice de dispersión

    struct DispersionTest: Sendable {
        let mean: Double
        let variance: Double
        /// varianza / media: ≈ 1 si los conteos son Poisson.
        let ratio: Double
        let statistic: Double
        let degreesOfFreedom: Int
        /// Probabilidad bilateral de un D tan alejado de n−1 si el modelo es Poisson.
        let pValue: Double
    }

    static func dispersionTest(_ counts: [Int]) -> DispersionTest? {
        let n = counts.count
        guard n >= 2 else { return nil }
        let mean = Double(counts.reduce(0, +)) / Double(n)
        guard mean > 0 else { return nil }
        let ss = counts.reduce(0.0) { $0 + pow(Double($1) - mean, 2) }
        let variance = ss / Double(n - 1)
        let d = ss / mean
        let df = n - 1
        let lowerTail = chiSquareCDF(d, degreesOfFreedom: Double(df))
        let p = min(1, 2 * min(lowerTail, 1 - lowerTail))
        return DispersionTest(mean: mean, variance: variance, ratio: variance / mean,
                              statistic: d, degreesOfFreedom: df, pValue: p)
    }

    // MARK: - Bondad de ajuste χ²

    struct GoodnessOfFit: Sendable {
        struct Group: Sendable {
            let label: String
            let observed: Int
            let expected: Double
        }
        let groups: [Group]
        let statistic: Double
        /// clases − 1 − 1 (se estimó λ con los mismos datos).
        let degreesOfFreedom: Int
        let pValue: Double
    }

    /// Agrupa los valores 0, 1, 2… en clases con frecuencia esperada ≥ 5 (la última es "≥ k").
    /// Devuelve nil si quedan menos de 3 clases: la prueba no tendría grados de libertad.
    static func goodnessOfFit(_ counts: [Int], minExpected: Double = 5) -> GoodnessOfFit? {
        let n = counts.count
        guard n > 0 else { return nil }
        let lambda = Double(counts.reduce(0, +)) / Double(n)
        guard lambda > 0, let maxCount = counts.max() else { return nil }

        var observed = [Int](repeating: 0, count: maxCount + 1)
        for c in counts { observed[c] += 1 }

        var groups: [GoodnessOfFit.Group] = []
        var start = 0, obs = 0, exp = 0.0
        for k in 0...maxCount {
            obs += observed[k]
            exp += Double(n) * pmf(k, lambda: lambda)
            if exp >= minExpected {
                groups.append(.init(label: start == k ? "\(k)" : "\(start)–\(k)", observed: obs, expected: exp))
                start = k + 1; obs = 0; exp = 0
            }
        }
        // Cola: todo lo que falta hasta infinito (P(X ≥ start)).
        let tailExpected = Double(n) * (1 - cdf(start - 1, lambda: lambda))
        if let last = groups.last, tailExpected < minExpected {
            groups[groups.count - 1] = .init(label: "≥ \(last.label.split(separator: "–").first ?? "")",
                                            observed: last.observed + obs, expected: last.expected + tailExpected)
        } else {
            groups.append(.init(label: "≥ \(start)", observed: obs, expected: tailExpected))
        }

        let df = groups.count - 2
        guard df >= 1 else { return nil }
        let x2 = groups.reduce(0.0) { $0 + pow(Double($1.observed) - $1.expected, 2) / $1.expected }
        let p = 1 - chiSquareCDF(x2, degreesOfFreedom: Double(df))
        return GoodnessOfFit(groups: groups, statistic: x2, degreesOfFreedom: df, pValue: p)
    }

    // MARK: - χ²

    static func chiSquareCDF(_ x: Double, degreesOfFreedom k: Double) -> Double {
        x <= 0 ? 0 : regularizedGammaP(k / 2, x / 2)
    }

    static func chiSquareQuantile(_ p: Double, degreesOfFreedom k: Double) -> Double {
        guard p > 0 else { return 0 }
        var lo = 0.0, hi = max(1.0, k)
        while chiSquareCDF(hi, degreesOfFreedom: k) < p { hi *= 2 }
        for _ in 0..<200 {
            let mid = (lo + hi) / 2
            if chiSquareCDF(mid, degreesOfFreedom: k) < p { lo = mid } else { hi = mid }
            if hi - lo < 1e-12 * max(1, hi) { break }
        }
        return (lo + hi) / 2
    }

    // MARK: - Gamma incompleta regularizada

    /// P(a, x) = γ(a, x) / Γ(a).
    static func regularizedGammaP(_ a: Double, _ x: Double) -> Double {
        guard x > 0 else { return 0 }
        if x < a + 1 {
            // Serie: γ(a,x) = e^{−x} x^a Σ xⁿ / (a(a+1)…(a+n))
            var term = 1 / a, sum = term, ap = a
            for _ in 0..<1000 {
                ap += 1
                term *= x / ap
                sum += term
                if abs(term) < abs(sum) * 1e-15 { break }
            }
            return sum * exp(-x + a * log(x) - lgamma(a))
        } else {
            // Fracción continua (Lentz) para Q(a, x).
            let tiny = 1e-300
            var b = x + 1 - a, c = 1 / tiny, d = 1 / b, h = d
            for i in 1...1000 {
                let an = -Double(i) * (Double(i) - a)
                b += 2
                d = an * d + b; if abs(d) < tiny { d = tiny }
                c = b + an / c; if abs(c) < tiny { c = tiny }
                d = 1 / d
                let delta = d * c
                h *= delta
                if abs(delta - 1) < 1e-15 { break }
            }
            return 1 - exp(-x + a * log(x) - lgamma(a)) * h
        }
    }
}
