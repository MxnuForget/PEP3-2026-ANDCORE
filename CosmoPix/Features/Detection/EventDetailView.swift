//
//  EventDetailView.swift
//  CosmoPix
//
//  Detalle de un evento candidato: el recorte ampliado píxel a píxel y el frame
//  completo con la posición del evento marcada. Ambas imágenes se abren a
//  pantalla completa con zoom (pellizcar) y desplazamiento (arrastrar).
//  El realce es solo para verlas: los valores numéricos son los originales.
//

import CoreGraphics
import ImageIO
import SwiftUI

struct EventDetailView: View {
    let event: CandidateEvent
    let directory: URL

    @State private var crop: CGImage?
    @State private var frame: CGImage?
    @State private var frameMissing = false
    @State private var fullScreen: FullScreenImage?

    @AppStorage(InterfaceMode.scientificKey) private var scientific = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                hero

                FunFact(text: event.kind.friendlyExplanation, systemImage: "questionmark.bubble.fill", tint: event.kind.tint)

                Panel(title: "Dónde ocurrió en el sensor", systemImage: "viewfinder", tint: Theme.violet) {
                    if frameMissing {
                        Text("El frame completo no se guardó en esta sesión.")
                            .foregroundStyle(Theme.secondaryText)
                    } else {
                        imageButton(frame, title: "Frame \(event.frameIndex)", marker: markerPosition) {
                            ZStack { Color.black; ProgressView() }
                        }
                        .aspectRatio(4 / 3, contentMode: .fit)
                    }
                    Text("Esta es la imagen completa del sensor tapado. El círculo marca el destello. Tócala para ampliarla.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }

                Panel(title: "Datos del evento", systemImage: "list.bullet.rectangle", tint: Theme.cyan) {
                    MetricRow(label: "Momento", value: Self.timeLabel(event.t))
                    MetricRow(label: "Píxeles encendidos", value: "\(event.pixelCount)")
                    MetricRow(label: "Brillo máximo", value: "\(event.peak) de 255")
                    MetricRow(label: "Forma", value: event.elongation >= 2 ? "Alargada (\(String(format: "%.1f", event.elongation))×)" : "Redonda")
                    if scientific {
                        Divider().overlay(.white.opacity(0.1))
                        MetricRow(label: "Tipo", value: event.kind.label)
                        MetricRow(label: "Frame", value: "\(event.frameIndex)")
                        MetricRow(label: "Posición (x, y)", value: "(\(Int(event.x)), \(Int(event.y)))")
                        MetricRow(label: "Tamaño", value: "\(event.width) × \(event.height) px")
                        MetricRow(label: "Integral", value: String(format: "%.0f", event.integral))
                        MetricRow(label: "Alargamiento √(λ₁/λ₂)", value: String(format: "%.2f", event.elongation))
                    }
                }
            }
            .padding()
        }
        .instrumentScreen()
        .navigationTitle("Evento #\(event.id)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            let url = directory.appending(path: event.cropFile)
            if FileManager.default.fileExists(atPath: url.path()) {
                ShareLink(item: url) { Label("Recorte PNG", systemImage: "square.and.arrow.up") }
            }
        }
        .fullScreenCover(item: $fullScreen) { item in
            ZoomableImageScreen(item: item)
        }
        .task {
            let cropURL = directory.appending(path: event.cropFile)
            let frameURL = directory.appending(path: event.frameFile)
            crop = await Task.detached(priority: .userInitiated) { EventImages.heat(cropURL) }.value
            guard !event.frameFile.isEmpty, FileManager.default.fileExists(atPath: frameURL.path()) else {
                frameMissing = true
                return
            }
            frame = await Task.detached(priority: .userInitiated) { EventImages.brightened(frameURL, gain: 8) }.value
            if frame == nil { frameMissing = true }
        }
    }

    private var hero: some View {
        VStack(spacing: 14) {
            imageButton(crop, title: "Recorte de 48 × 48 px", marker: nil) {
                ZStack { Color.black; ProgressView() }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 300)
            .shadow(color: event.kind.tint.opacity(0.6), radius: 24)

            Label(event.kind.friendlyName, systemImage: event.kind.icon)
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Theme.gradient(event.kind.tint), in: Capsule())
            Text("Cada cuadrito es un píxel del sensor, ampliado. Los colores muestran el brillo: amarillo es lo más brillante.")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    static func timeLabel(_ t: Double) -> String {
        let s = Int(t)
        return s >= 3600 ? "\(s / 3600) h \(s % 3600 / 60) min \(s % 60) s" : "\(s / 60) min \(s % 60) s"
    }

    /// Posición del evento en coordenadas normalizadas (0…1) del frame.
    private var markerPosition: CGPoint? {
        guard let frame else { return nil }
        return CGPoint(x: event.x / Double(frame.width), y: event.y / Double(frame.height))
    }

    @ViewBuilder
    private func imageButton(_ image: CGImage?, title: String, marker: CGPoint?,
                             @ViewBuilder placeholder: () -> some View) -> some View {
        if let image {
            Button {
                fullScreen = FullScreenImage(image: image, title: title, marker: marker)
            } label: {
                PixelImage(image: image, marker: marker, markerScale: 1)
                    .clipShape(.rect(cornerRadius: 8))
            }
            .buttonStyle(.plain)
        } else {
            placeholder().clipShape(.rect(cornerRadius: 8))
        }
    }
}

// MARK: - Imagen con marcador

struct FullScreenImage: Identifiable {
    let id = UUID()
    let image: CGImage
    let title: String
    let marker: CGPoint?
}

/// Imagen sin suavizado (cada píxel del sensor se ve como un cuadrado) con un círculo opcional.
private struct PixelImage: View {
    let image: CGImage
    let marker: CGPoint?
    /// Factor de zoom actual: el círculo mantiene su grosor en pantalla.
    let markerScale: CGFloat

    var body: some View {
        Image(decorative: image, scale: 1)
            .interpolation(.none)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .overlay {
                if let marker {
                    GeometryReader { geo in
                        Circle()
                            .stroke(Theme.accent, lineWidth: 2.5 / markerScale)
                            .frame(width: 36 / markerScale, height: 36 / markerScale)
                            .position(x: marker.x * geo.size.width, y: marker.y * geo.size.height)
                    }
                }
            }
    }
}

// MARK: - Pantalla completa con zoom

private struct ZoomableImageScreen: View {
    let item: FullScreenImage
    @Environment(\.dismiss) private var dismiss

    @State private var scale: CGFloat = 1
    @State private var steadyScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var steadyOffset: CGSize = .zero

    private let maxScale: CGFloat = 60

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                PixelImage(image: item.image, marker: item.marker, markerScale: scale)
                    .scaleEffect(scale)
                    .offset(offset)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .contentShape(Rectangle())
                    .gesture(zoom.simultaneously(with: pan))
                    .onTapGesture(count: 2) { toggleZoom() }
            }
            .clipped()
            .background(.black)
            .navigationTitle(item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Cerrar") { dismiss() }
                }
                ToolbarItem(placement: .bottomBar) {
                    Text(String(format: "×%.1f", scale))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.secondaryText)
                }
                if item.marker != nil {
                    ToolbarItem(placement: .bottomBar) {
                        Button("Ir al evento", systemImage: "scope") { focusOnEvent() }
                            .labelStyle(.titleAndIcon)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var zoom: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(maxScale, max(1, steadyScale * value.magnification))
                // Mantiene centrado el mismo punto de la imagen mientras se amplía.
                let ratio = scale / steadyScale
                offset = CGSize(width: steadyOffset.width * ratio, height: steadyOffset.height * ratio)
            }
            .onEnded { _ in
                steadyScale = scale
                steadyOffset = offset
                if scale <= 1.01 { reset() }
            }
    }

    private var pan: some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1 else { return }
                offset = CGSize(width: steadyOffset.width + value.translation.width,
                                height: steadyOffset.height + value.translation.height)
            }
            .onEnded { _ in steadyOffset = offset }
    }

    private func toggleZoom() {
        if scale > 1 {
            withAnimation(.snappy) { reset() }
        } else if item.marker != nil {
            focusOnEvent()
        } else {
            withAnimation(.snappy) { scale = 3; steadyScale = 3 }
        }
    }

    /// Acerca ×12 con el evento en el centro de la pantalla.
    private func focusOnEvent() {
        guard let m = item.marker else { return }
        let target: CGFloat = 12
        let size = fittedSize
        withAnimation(.snappy) {
            scale = target
            steadyScale = target
            offset = CGSize(width: (0.5 - m.x) * size.width * target,
                            height: (0.5 - m.y) * size.height * target)
            steadyOffset = offset
        }
    }

    /// Tamaño aproximado de la imagen ajustada al ancho de la pantalla.
    private var fittedSize: CGSize {
        let width = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen.bounds.width ?? 400
        return CGSize(width: width, height: width * CGFloat(item.image.height) / CGFloat(item.image.width))
    }

    private func reset() {
        scale = 1
        steadyScale = 1
        offset = .zero
        steadyOffset = .zero
    }
}

// MARK: - Carga de imágenes

nonisolated enum EventImages {
    /// Carga una imagen en escala de grises de 8 bits.
    private static func grayPixels(_ url: URL) -> (pixels: [UInt8], width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h)
        let drawn = pixels.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return drawn ? (pixels, w, h) : nil
    }

    private static func makeImage(_ pixels: [UInt8], _ w: Int, _ h: Int) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: w,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    /// Recorte con el contraste estirado (mín→0, máx→255) solo para verlo.
    static func stretched(_ url: URL) -> CGImage? {
        guard let gray = grayPixels(url) else { return nil }
        var pixels = gray.pixels
        let (w, h) = (gray.width, gray.height)
        guard let lo = pixels.min(), let hi = pixels.max(), hi > lo else { return makeImage(pixels, w, h) }
        let scale = 255 / Double(hi - lo)
        for i in pixels.indices { pixels[i] = UInt8(min(255, Double(pixels[i] - lo) * scale)) }
        return makeImage(pixels, w, h)
    }

    /// Recorte estirado y pintado con una paleta de calor (negro → violeta → magenta → naranja → amarillo).
    /// Solo cambia cómo se ve: el valor de cada píxel sigue siendo el mismo.
    static func heat(_ url: URL) -> CGImage? {
        guard let (pixels, w, h) = grayPixels(url) else { return nil }
        let lo = pixels.min() ?? 0, hi = pixels.max() ?? 255
        let range = Double(max(1, Int(hi) - Int(lo)))
        let lut = heatLUT
        var rgba = [UInt8](repeating: 255, count: w * h * 4)
        for i in pixels.indices {
            let v = Int((Double(Int(pixels[i]) - Int(lo)) / range * 255).rounded())
            let c = lut[min(255, max(0, v))]
            rgba[i * 4] = c.0; rgba[i * 4 + 1] = c.1; rgba[i * 4 + 2] = c.2
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    private static let heatLUT: [(UInt8, UInt8, UInt8)] = {
        let stops: [(Double, Double, Double, Double)] = [
            (0.00, 0, 0, 0), (0.25, 50, 12, 110), (0.50, 190, 30, 160),
            (0.75, 255, 125, 20), (1.00, 255, 245, 180),
        ]
        return (0...255).map { i in
            let t = Double(i) / 255
            let j = min(stops.count - 2, stops.lastIndex { $0.0 <= t } ?? 0)
            let a = stops[j], b = stops[j + 1]
            let f = (t - a.0) / (b.0 - a.0)
            return (UInt8(a.1 + (b.1 - a.1) * f), UInt8(a.2 + (b.2 - a.2) * f), UInt8(a.3 + (b.3 - a.3) * f))
        }
    }()

    /// Frame completo con el brillo multiplicado (el fondo de un dark frame es casi 0).
    static func brightened(_ url: URL, gain: Int) -> CGImage? {
        guard let gray = grayPixels(url) else { return nil }
        var pixels = gray.pixels
        let (w, h) = (gray.width, gray.height)
        pixels.withUnsafeMutableBufferPointer { buf in
            for i in buf.indices { buf[i] = UInt8(min(255, Int(buf[i]) * gain)) }
        }
        return makeImage(pixels, w, h)
    }
}
