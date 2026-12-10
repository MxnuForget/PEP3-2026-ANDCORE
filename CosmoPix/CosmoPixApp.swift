//
//  CosmoPixApp.swift
//  CosmoPix
//
//  Created by Emanuel  on 1/12/26.
//

import SwiftUI

@main
struct CosmoPixApp: App {
    // Servicios compartidos por todas las pantallas.
    @State private var camera = CameraAuthorization()
    @State private var device = DeviceMonitor()
    @State private var capture = CaptureController()
    @State private var store = SessionStore()
    @State private var uploader = PiUploader()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(camera)
                .environment(device)
                .environment(capture)
                .environment(store)
                .environment(uploader)
        }
    }
}
