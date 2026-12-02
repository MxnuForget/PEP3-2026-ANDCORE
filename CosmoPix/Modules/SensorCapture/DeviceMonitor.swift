//
//  DeviceMonitor.swift
//  CosmoPix — Módulo 1: Sensor Capture
//
//  Estado del dispositivo relevante para el experimento:
//  - Estado térmico: el ruido térmico del CMOS crece con la temperatura,
//    así que se registra junto a cada sesión.
//  - Batería y almacenamiento libre: las sesiones pueden ser largas.
//

import Foundation
import Observation
import UIKit

@Observable
final class DeviceMonitor {
    private(set) var thermalState: ProcessInfo.ThermalState = ProcessInfo.processInfo.thermalState
    private(set) var batteryLevel: Float = -1      // -1 = no disponible (simulador)
    private(set) var batteryState: UIDevice.BatteryState = .unknown
    private(set) var freeStorageBytes: Int64?

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        refresh()
    }

    func refresh() {
        thermalState = ProcessInfo.processInfo.thermalState
        batteryLevel = UIDevice.current.batteryLevel
        batteryState = UIDevice.current.batteryState
        let values = try? URL.documentsDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        freeStorageBytes = values?.volumeAvailableCapacityForImportantUsage
    }

    var thermalLabel: String { thermalState.label }

    var batteryLabel: String {
        guard batteryLevel >= 0 else { return "No disponible" }
        let pct = Int((batteryLevel * 100).rounded())
        let charging = batteryState == .charging || batteryState == .full
        return "\(pct)%" + (charging ? " ⚡︎" : "")
    }

    var storageLabel: String {
        guard let bytes = freeStorageBytes else { return "—" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
