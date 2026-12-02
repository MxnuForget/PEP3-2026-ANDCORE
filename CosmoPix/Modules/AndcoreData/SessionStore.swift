//
//  SessionStore.swift
//  CosmoPix — Módulo 4: ANDCORE Data
//
//  Lee y escribe las sesiones en Documents/Sessions/<fecha>/.
//  La carpeta es visible desde la app Archivos y desde Finder
//  (UIFileSharingEnabled), para exportar los datos a ANDCORE.
//
//  Estructura de cada sesión:
//    session.json   metadatos (ExperimentSession)
//    frames.csv     una fila por frame procesado
//    frames/        frames guardados en PNG de 8 bits sin pérdida (plano Y)
//

import Foundation
import Observation

@Observable
final class SessionStore {
    private(set) var sessions: [ExperimentSession] = []

    init() { reload() }

    var totalFrames: Int { sessions.reduce(0) { $0 + $1.frameCount } }
    var totalCandidates: Int { sessions.reduce(0) { $0 + ($1.detection?.candidateCount ?? 0) } }
    var totalTracks: Int { sessions.reduce(0) { $0 + ($1.detection?.trackCount ?? 0) } }

    func reload() {
        let fm = FileManager.default
        let root = Self.rootURL
        let dirs = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        sessions = dirs
            .compactMap { try? Self.read(from: $0) }
            .sorted { $0.startDate > $1.startDate }
    }

    // MARK: - Archivos (utilizables desde cualquier hilo)

    nonisolated static var rootURL: URL {
        URL.documentsDirectory.appending(path: "Sessions", directoryHint: .isDirectory)
    }

    nonisolated static func directory(for session: ExperimentSession) -> URL {
        rootURL.appending(path: session.directoryName, directoryHint: .isDirectory)
    }

    nonisolated static func csvURL(for session: ExperimentSession) -> URL {
        directory(for: session).appending(path: "frames.csv")
    }

    /// Nombre de carpeta ordenable y legible, p. ej. "2026-12-02_14-03-27".
    nonisolated static func makeDirectoryName(for date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return f.string(from: date)
    }

    nonisolated static func write(_ session: ExperimentSession) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(session)
        try data.write(to: directory(for: session).appending(path: "session.json"), options: .atomic)
    }

    nonisolated static func read(from directory: URL) throws -> ExperimentSession {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try Data(contentsOf: directory.appending(path: "session.json"))
        return try decoder.decode(ExperimentSession.self, from: data)
    }
}
