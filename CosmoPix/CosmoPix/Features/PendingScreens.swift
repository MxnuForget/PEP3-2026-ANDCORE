//
//  PendingScreens.swift
//  CosmoPix
//
//  Pantalla 4. Se reemplaza por su implementación real
//  en la prioridad 4; hasta entonces dicen honestamente qué falta.
//

import SwiftUI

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
