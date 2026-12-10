//
//  EventKindStyle.swift
//  CosmoPix
//
//  Nombres, colores y explicaciones de cada tipo de evento para el público general.
//

import SwiftUI

extension CandidateEvent.Kind {
    var friendlyName: String {
        switch self {
        case .track: "Posible partícula cruzando"
        case .point: "Destello puntual"
        case .hotPixel: "Píxel caliente"
        }
    }

    var shortName: String {
        switch self {
        case .track: "Traza"
        case .point: "Destello"
        case .hotPixel: "Caliente"
        }
    }

    var friendlyExplanation: String {
        switch self {
        case .track:
            "Dejó una línea de píxeles encendidos. Así se ve una partícula que atraviesa el sensor en diagonal, como una piedra que roza el agua. Es el tipo de evento más interesante."
        case .point:
            "Un pequeño punto brillante. Puede ser una partícula que entró casi de frente al sensor, o ruido del propio sensor. Por eso decimos que es un candidato."
        case .hotPixel:
            "Un píxel defectuoso que se enciende siempre en el mismo lugar. No es una partícula: la app lo reconoce y lo descarta."
        }
    }

    var tint: Color {
        switch self {
        case .track: Theme.magenta
        case .point: Theme.cyan
        case .hotPixel: .gray
        }
    }

    var icon: String {
        switch self {
        case .track: "bolt.fill"
        case .point: "sparkle"
        case .hotPixel: "xmark.circle"
        }
    }
}
