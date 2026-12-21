import AppKit
@preconcurrency import MetalKit
import QuartzCore
import SwiftUI
import LyromorphCore

@MainActor
private enum ArtworkImageCache {
    struct Key: Hashable {
        let trackID: String?
        let byteCount: Int
        let head: Data
        let tail: Data
    }

    private struct Entry {
        let key: Key
        let image: NSImage
    }

    private static var entries: [Entry] = []
    private static let maxEntries = 4

    static func image(for track: TrackMetadata?) -> NSImage? {
        guard let data = track?.artworkData, !data.isEmpty else { return nil }
        let key = Key(
            trackID: track?.persistentID,
            byteCount: data.count,
            head: data.prefix(16),
            tail: data.suffix(16)
        )
        if let index = entries.firstIndex(where: { $0.key == key }) {
            let entry = entries.remove(at: index)
            entries.append(entry)
            return entry.image
        }
        guard let decoded = NSImage(data: data) else { return nil }
        entries.append(Entry(key: key, image: decoded))
        if entries.count > maxEntries {
            entries.removeFirst()
        }
        return decoded
    }
}

public struct UniversalBackgroundView: View {
    public var state: VisualizerFrameState
    public var isActive: Bool

    @State private var breathing = false

    public init(state: VisualizerFrameState, isActive: Bool = true) {
        self.state = state
        self.isActive = isActive
    }

    public var body: some View {
        let artPalette = state.resolvedArtworkPalette
        let artworkImage = ArtworkImageCache.image(for: state.playback.track)
        ZStack {
            switch state.backgroundMode {
            case .pureBlack:
                Color.black.ignoresSafeArea()
            case .ambientMesh:
                ZStack {
                    artPalette.deepBackground.swiftUIColor.ignoresSafeArea()
                    if SharedMetalContext.shared != nil {
                        AmbientCanvasView(
                            palette: artPalette,
                            audio: state.audio,
                            isActive: isActive,
                            allowsMotion: state.allowsAmbientMotion,
                            targetFPS: state.targetFPS
                        )
                        .ignoresSafeArea()
                    }
                    if let artworkImage {
                        Image(nsImage: artworkImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: max(1, state.viewport.width), height: max(1, state.viewport.height))
                            .blur(radius: 70)
                            .saturation(1.15)
                            .opacity(0.24)
                            .scaleEffect(1.24)
                            .clipped()
                            .ignoresSafeArea()
                            .allowsHitTesting(false)
                    }
                    RadialGradient(
                        colors: [.black.opacity(0.22), .black.opacity(0.60)],
                        center: .center,
                        startRadius: min(state.viewport.width, state.viewport.height) * 0.14,
                        endRadius: max(state.viewport.width, state.viewport.height) * 0.72
                    )
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                }
            case .fullBleedArtwork:
                fullBleedArtwork(artPalette: artPalette, artworkImage: artworkImage)
            case .fluidArtworkMask:
                fluidArtworkMask(artPalette: artPalette, artworkImage: artworkImage)
            }
        }
        .onAppear { breathing = true }
    }

    private func fullBleedArtwork(artPalette: ColorPalette, artworkImage: NSImage?) -> some View {
        ZStack {
            if let artworkImage {
                Image(nsImage: artworkImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: max(1, state.viewport.width), height: max(1, state.viewport.height))
                    .scaleEffect(state.allowsAmbientMotion && breathing ? 1.025 : 1.0)
                    .animation(
                        state.allowsAmbientMotion ? .easeInOut(duration: 4.5).repeatForever(autoreverses: true) : nil,
                        value: breathing
                    )
                    .clipped()
                    .ignoresSafeArea()
            } else {
                LinearGradient(
                    colors: [
                        artPalette.primary.swiftUIColor.opacity(0.42),
                        artPalette.deepBackground.swiftUIColor
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            }
            artPalette.deepBackground.swiftUIColor
                .opacity(0.54)
                .ignoresSafeArea()
            RadialGradient(
                colors: [.clear, .black.opacity(0.72)],
                center: .center,
                startRadius: min(state.viewport.width, state.viewport.height) * 0.14,
                endRadius: max(state.viewport.width, state.viewport.height) * 0.72
            )
            .ignoresSafeArea()
        }
    }

    private func fluidArtworkMask(artPalette: ColorPalette, artworkImage: NSImage?) -> some View {
        let side = max(120, min(state.viewport.width, state.viewport.height) * 0.56)
        return ZStack {
            Color.black.ignoresSafeArea()
            if SharedMetalContext.shared != nil {
                FluidAuraMetalView(
                    audio: state.audio,
                    isActive: isActive,
                    allowsMotion: state.allowsAmbientMotion,
                    targetFPS: state.targetFPS
                )
                .ignoresSafeArea()
            } else {
                RadialGradient(
                    colors: [.white.opacity(0.28), .white.opacity(0.08), .clear],
                    center: .center,
                    startRadius: side * 0.18,
                    endRadius: side * 0.9
                )
                .ignoresSafeArea()
            }
            if let artworkImage {
                Image(nsImage: artworkImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: side, height: side)
                    .clipShape(Circle())
                    .opacity(0.45)
                    .blur(radius: 6)
            } else {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.white.opacity(0.22), artPalette.secondary.swiftUIColor.opacity(0.24), .clear],
                            center: .center,
                            startRadius: 8,
                            endRadius: side * 0.5
                        )
                    )
                    .frame(width: side, height: side)
            }
            Color.black.opacity(0.32).ignoresSafeArea()
        }
    }
}

public struct FluidAuraMetalView: NSViewRepresentable {
    public var audio: AudioEnergySnapshot
    public var isActive: Bool
    public var allowsMotion: Bool
    public var targetFPS: Int

    public init(audio: AudioEnergySnapshot, isActive: Bool = true, allowsMotion: Bool = true, targetFPS: Int = 60) {
        self.audio = audio
        self.isActive = isActive
        self.allowsMotion = allowsMotion
        self.targetFPS = targetFPS
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public func makeNSView(context: Context) -> MTKView {
        let metal = SharedMetalContext.shared
        let view = MTKView(frame: .zero, device: metal?.device)
        view.preferredFramesPerSecond = MetalFramePacing.clampedFPS(targetFPS)
        view.enableSetNeedsDisplay = false
        view.isPaused = true
        if let metal, let renderer = FluidAuraRenderer(metal: metal) {
            context.coordinator.renderer = renderer
            view.delegate = renderer
        }
        return view
    }

    public func updateNSView(_ view: MTKView, context: Context) {
        let clampedFPS = MetalFramePacing.clampedFPS(targetFPS)
        if view.preferredFramesPerSecond != clampedFPS {
            view.preferredFramesPerSecond = clampedFPS
        }
        let changed = context.coordinator.renderer?.update(
            audio: audio,
            size: view.drawableSize,
            allowsMotion: allowsMotion
        ) ?? true
        let continuous = isActive && allowsMotion && context.coordinator.renderer != nil
        view.enableSetNeedsDisplay = !continuous
        view.isPaused = !continuous
        if !continuous, changed { view.setNeedsDisplay(view.bounds) }
    }

    public static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
        coordinator.renderer = nil
    }

    @MainActor public final class Coordinator {
        fileprivate var renderer: FluidAuraRenderer?
    }
}

private struct FluidAuraUniforms {
    var viewportSize = SIMD2<Float>(1_440, 900)
    var time: Float = 0
    var bass: Float = 0
    var mid: Float = 0
    var rms: Float = 0
    var onset: Float = 0
    var padding: Float = 0
}

private struct FluidAuraSignature: Equatable {
    let size: CGSize
    let allowsMotion: Bool
}

@MainActor
private final class FluidAuraRenderer: NSObject, MTKViewDelegate {
    private let metal: SharedMetalContext
    private let pipeline: MTLRenderPipelineState
    private let startedAt = CACurrentMediaTime()
    private var uniforms = FluidAuraUniforms()
    private var allowsMotion = true
    private var invalidation = RenderInvalidation<FluidAuraSignature>()

    init?(metal: SharedMetalContext) {
        guard let pipeline = metal.pipeline(
            key: "fluidAura.bgra8",
            shaderResource: "FluidAura",
            vertexFunction: "fluidAuraVertex",
            fragmentFunction: "fluidAuraFragment"
        ) else {
            return nil
        }
        self.metal = metal
        self.pipeline = pipeline
    }

    func update(audio: AudioEnergySnapshot, size: CGSize, allowsMotion: Bool) -> Bool {
        self.allowsMotion = allowsMotion
        let changed = invalidation.needsDisplay(for: FluidAuraSignature(size: size, allowsMotion: allowsMotion))
        uniforms.viewportSize = SIMD2(Float(size.width), Float(size.height))
        uniforms.bass = allowsMotion ? audio.bass : 0
        uniforms.mid = allowsMotion ? audio.mid : 0
        uniforms.rms = allowsMotion ? audio.rms : 0
        uniforms.onset = allowsMotion ? audio.onsetPulse : 0
        return changed
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange drawableSize: CGSize) {}

    func draw(in view: MTKView) {
        guard let descriptor = view.currentRenderPassDescriptor,
              let buffer = metal.commandQueue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: descriptor) else { return }
        uniforms.time = allowsMotion ? Float(CACurrentMediaTime() - startedAt) : 0
        encoder.setRenderPipelineState(pipeline)
        withUnsafeBytes(of: &uniforms) { bytes in
            encoder.setFragmentBytes(bytes.baseAddress!, length: MemoryLayout<FluidAuraUniforms>.stride, index: 0)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        if let drawable = view.currentDrawable { buffer.present(drawable) }
        buffer.commit()
    }
}
