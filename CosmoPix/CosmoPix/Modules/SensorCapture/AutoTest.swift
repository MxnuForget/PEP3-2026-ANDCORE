//
//  AutoTest.swift
//  CosmoPix — Módulo 1: Sensor Capture
//
//  Modo de prueba automática, solo para desarrollo. Desde la Mac se abre la app con:
//    xcrun devicectl device process launch --console ... com.andcore.CosmoPix \
//        -autotest exp=0.25 iso=max secs=20 maxpx=0 reapply=1 every=5
//  La app inicia una sesión con esos parámetros, la detiene a los `secs` segundos
//  y escribe en la consola lo que realmente ocurrió. Sin -autotest no hace nada.
//

import Foundation

enum AutoTest {
    static func configuration() -> (config: CaptureConfiguration, seconds: Int)? {
        let args = ProcessInfo.processInfo.arguments
        guard let start = args.firstIndex(of: "-autotest") else { return nil }

        var values: [String: String] = [:]
        for arg in args[(start + 1)...] {
            let parts = arg.split(separator: "=", maxSplits: 1)
            if parts.count == 2 { values[String(parts[0])] = String(parts[1]) }
        }

        let iso: CaptureConfiguration.ISOMode = switch values["iso"] {
        case "min": .minimum
        case "mid": .medium
        default: .maximum
        }
        var config = CaptureConfiguration(
            exposureSeconds: Double(values["exp"] ?? "") ?? 1,
            isoMode: iso,
            saveEveryNthFrame: Int(values["every"] ?? "") ?? 10,
            maxDurationMinutes: 0
        )
        config.maxFormatPixels = Int(values["maxpx"] ?? "") ?? 0
        config.reapplyAfterStart = values["reapply"] != "0"
        return (config, Int(values["secs"] ?? "") ?? 20)
    }

    static func runIfRequested(camera: CameraAuthorization, capture: CaptureController, store: SessionStore) async {
        guard let (config, seconds) = configuration() else { return }
        guard camera.isAuthorized else {
            print("[CosmoPix] AUTOTEST sin permiso de cámara")
            return
        }
        print("[CosmoPix] AUTOTEST inicio: exp=\(config.exposureSeconds) iso=\(config.isoMode.rawValue) maxpx=\(config.maxFormatPixels) reapply=\(config.reapplyAfterStart) secs=\(seconds)")
        await capture.start(config: config, detection: AppSettings.detectionParameters(), thermalState: ProcessInfo.processInfo.thermalState.label, store: store)
        if case .failed(let message) = capture.phase {
            print("[CosmoPix] AUTOTEST no pudo iniciar: \(message)")
            return
        }
        try? await Task.sleep(for: .seconds(seconds))
        await capture.stop(reason: "Prueba automática completada", thermalState: ProcessInfo.processInfo.thermalState.label)
        print("[CosmoPix] AUTOTEST fin: \(capture.current?.endReason ?? "—") frames=\(capture.frames) analizados=\(capture.current?.detection?.framesAnalyzed ?? -1) candidatos=\(capture.current?.detection?.candidateCount ?? -1) trazas=\(capture.current?.detection?.trackCount ?? -1) calientes=\(capture.current?.detection?.hotPixelCount ?? -1) carpeta=\(capture.current?.directoryName ?? "—")")
    }
}
