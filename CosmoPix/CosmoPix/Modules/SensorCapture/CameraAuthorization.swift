//
//  CameraAuthorization.swift
//  CosmoPix — Módulo 1: Sensor Capture
//
//  Estado y solicitud del permiso de cámara (AVFoundation).
//  El texto del permiso está en INFOPLIST_KEY_NSCameraUsageDescription.
//

import AVFoundation
import Observation

@Observable
final class CameraAuthorization {
    private(set) var status: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)

    var isAuthorized: Bool { status == .authorized }

    func refresh() {
        status = AVCaptureDevice.authorizationStatus(for: .video)
    }

    /// Muestra el diálogo del sistema (solo la primera vez; después iOS devuelve la decisión guardada).
    func request() async {
        _ = await AVCaptureDevice.requestAccess(for: .video)
        refresh()
    }

    var label: String {
        switch status {
        case .authorized: "Autorizado"
        case .denied: "Denegado"
        case .restricted: "Restringido"
        case .notDetermined: "Sin solicitar"
        @unknown default: "Desconocido"
        }
    }
}
