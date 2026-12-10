//
//  PiUploader.swift
//  CosmoPix — Módulo 4: ANDCORE Data
//
//  Envía las sesiones a la Raspberry Pi por la red local (Wi-Fi), incluso
//  mientras se captura. Cada minuto revisa Documents/Sessions y sube por HTTP
//  los archivos nuevos o que cambiaron:
//
//      PUT http://<pi>:8000/upload/<sesión>/<ruta del archivo>
//
//  Los PNG se suben una sola vez; los CSV y session.json crecen durante la
//  captura, así que se vuelven a subir cuando cambian (como mucho cada 5 min).
//  Si la Pi no responde, se reintenta en el siguiente ciclo: no se pierde nada,
//  porque todo sigue guardado en el iPhone.
//
//  El servidor de la Pi está en raspberry/cosmopix_receiver.py.
//

import Foundation
import Observation

@Observable
final class PiUploader {
    enum Status: Equatable {
        case disabled
        case idle
        case checking
        case uploading(done: Int, total: Int)
        case unreachable(String)
    }

    enum Key {
        static let enabled = "pi.enabled"
        static let address = "pi.address"
    }

    private(set) var status: Status = .disabled
    private(set) var lastSync: Date?
    private(set) var filesSent = 0
    private(set) var bytesSent: Int64 = 0

    /// Tamaño y fecha de cada archivo ya enviado (ruta relativa a Sessions/).
    private var sent: [String: Sent] = [:]
    private var loop: Task<Void, Never>?
    private var running = false

    /// Archivos que crecen durante la captura: se reenvían como mucho cada 5 min.
    nonisolated private static let growingResendInterval: TimeInterval = 300

    struct Sent: Codable {
        var size: Int64
        var date: Date
    }

    private static var manifestURL: URL { URL.documentsDirectory.appending(path: "Upload/sent.json") }

    init() {
        if let data = try? Data(contentsOf: Self.manifestURL),
           let saved = try? JSONDecoder().decode([String: Sent].self, from: data) {
            sent = saved
        }
        filesSent = sent.count
        start()
    }

    var isEnabled: Bool { UserDefaults.standard.bool(forKey: Key.enabled) }
    var address: String { UserDefaults.standard.string(forKey: Key.address) ?? "" }

    var baseURL: URL? {
        let trimmed = address.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let withPort = trimmed.contains(":") ? trimmed : trimmed + ":8000"
        return URL(string: "http://" + withPort)
    }

    /// Arranca (o reinicia) el ciclo de sincronización.
    func start() {
        loop?.cancel()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.syncOnce()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    /// Sincroniza ya, sin esperar al próximo ciclo (al terminar una sesión o al cambiar la dirección).
    func syncNow() {
        Task { await syncOnce() }
    }

    /// Borra el registro de lo enviado: la próxima vez se vuelve a subir todo.
    func resendEverything() {
        sent = [:]
        saveManifest()
        filesSent = 0
        bytesSent = 0
        syncNow()
    }

    /// Comprueba que el servidor de la Pi responde.
    func ping() async -> Bool {
        guard let url = baseURL?.appending(path: "status") else { return false }
        var request = URLRequest(url: url, timeoutInterval: 4)
        request.httpMethod = "GET"
        guard let (_, response) = try? await URLSession.shared.data(for: request) else { return false }
        return (response as? HTTPURLResponse)?.statusCode == 200
    }

    // MARK: - Ciclo

    private func syncOnce() async {
        guard isEnabled, let base = baseURL else {
            status = .disabled
            return
        }
        guard !running else { return }
        running = true
        defer { running = false }

        status = .checking
        guard await ping() else {
            status = .unreachable("No responde \(address). ¿Está encendida la Pi y en el mismo Wi-Fi?")
            return
        }

        let pending = await Task.detached(priority: .utility) { [sent] in
            Self.pendingFiles(alreadySent: sent)
        }.value

        var done = 0
        for file in pending {
            if Task.isCancelled || !isEnabled { break }
            status = .uploading(done: done, total: pending.count)
            let url = base.appending(path: "upload").appending(path: file.relativePath)
            var request = URLRequest(url: url, timeoutInterval: 60)
            request.httpMethod = "PUT"
            request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
            do {
                let (_, response) = try await URLSession.shared.upload(for: request, fromFile: file.url)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                sent[file.relativePath] = Sent(size: file.size, date: Date())
                bytesSent += file.size
                done += 1
                if done.isMultiple(of: 25) { saveManifest() }
            } catch {
                status = .unreachable("Se cortó el envío: \(error.localizedDescription)")
                saveManifest()
                return
            }
        }
        saveManifest()
        filesSent = sent.count
        lastSync = Date()
        status = .idle
    }

    private func saveManifest() {
        try? FileManager.default.createDirectory(at: Self.manifestURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(sent).write(to: Self.manifestURL, options: .atomic)
    }

    // MARK: - Qué falta subir

    struct PendingFile: Sendable {
        let url: URL
        let relativePath: String
        let size: Int64
    }

    nonisolated private static func pendingFiles(alreadySent: [String: Sent]) -> [PendingFile] {
        let root = SessionStore.rootURL
        let keys: [URLResourceKey] = [.fileSizeKey, .isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys) else { return [] }
        let rootPath = root.standardizedFileURL.path(percentEncoded: false)
        var result: [PendingFile] = []
        let now = Date()
        for case let url as URL in enumerator {
            guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isRegularFile == true else { continue }
            let size = Int64(values.fileSize ?? 0)
            var relative = url.standardizedFileURL.path(percentEncoded: false)
            guard relative.hasPrefix(rootPath) else { continue }
            relative.removeFirst(rootPath.count)
            if relative.hasPrefix("/") { relative.removeFirst() }

            if let previous = alreadySent[relative] {
                guard previous.size != size else { continue }
                // Archivo que sigue creciendo: no reenviarlo a cada minuto.
                if now.timeIntervalSince(previous.date) < growingResendInterval { continue }
            }
            result.append(PendingFile(url: url, relativePath: relative, size: size))
        }
        // Primero los datos (CSV, JSON y recortes de eventos), después los frames.
        return result.sorted { priority($0.relativePath) < priority($1.relativePath) }
    }

    nonisolated private static func priority(_ path: String) -> Int {
        if path.hasSuffix(".json") || path.hasSuffix(".csv") { return 0 }
        if path.contains("/events/") { return 1 }
        return 2
    }
}
