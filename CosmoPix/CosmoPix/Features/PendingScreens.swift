//
//  PendingScreens.swift
//  CosmoPix
//
//  Pantallas 3 y 4. Se reemplazan por su implementación real
//  en las prioridades 3 y 4; hasta entonces dicen honestamente qué falta.
//

import SwiftUI

struct DetectionView: View {
    var body: some View {
        NavigationStack {
            PendingModuleView(
                title: "Sin eventos candidatos",
                systemImage: "sparkles",
                priority: "Prioridad 3",
                detail: "Aquí se verán las agrupaciones de píxeles brillantes detectadas en los dark frames."
            )
            .instrumentScreen()
            .navigationTitle("Detección")
        }
    }
}

struct AnalysisView: View {
    var body: some View {
        NavigationStack {
            PendingModuleView(
                title: "Sin datos para analizar",
                systemImage: "chart.bar.xaxis",
                priority: "Prioridad 4",
                detail: "Estadísticas de intensidad, tamaño y tasa de eventos por sesión."
            )
            .instrumentScreen()
            .navigationTitle("Análisis")
        }
    }
}
