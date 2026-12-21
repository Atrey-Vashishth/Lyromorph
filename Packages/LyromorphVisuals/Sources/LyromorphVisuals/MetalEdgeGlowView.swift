@preconcurrency import MetalKit
import QuartzCore
import SwiftUI
import LyromorphCore

public struct MetalEdgeGlowView: NSViewRepresentable {
    public var state: VisualizerFrameState
    public var isActive: Bool

    public init(state: VisualizerFrameState, isActive: Bool = true) {
        self.state = state
        self.isActive = isActive
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }

    public static func resolvedColors(for state: VisualizerFrameState) -> [LyromorphCore.RGBColor] {
        let art = state.resolvedArtworkPalette
        switch state.edgeGlow.colorMode {
        case .dynamicAlbumArt:
            return [art.primary, art.secondary, art.accent, art.primary]
        case let .customGradient(custom):
            return custom.isEmpty ? [art.primary, art.accent] : custom
        }
    }

    public func makeNSView(context: Context) -> PassthroughMTKView {
        let metal = SharedMetalContext.shared
        let view = PassthroughMTKView(frame: .zero, device: metal?.device)
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.preferredFramesPerSecond = MetalFramePacing.clampedFPS(state.targetFPS)
        view.enableSetNeedsDisplay = false
        view.layer?.isOpaque = false
        if let metal, let renderer = EdgeGlowRenderer(metal: metal) {
            _ = renderer.update(
                state: state,
                drawableSize: view.drawableSize,
                scale: CGFloat(state.safeArea.backingScale)
            )
            context.coordinator.renderer = renderer
            view.delegate = renderer
        }
        view.isPaused = true
        return view
    }

    public func updateNSView(_ view: PassthroughMTKView, context: Context) {
        let clampedFPS = MetalFramePacing.clampedFPS(state.targetFPS)
        if view.preferredFramesPerSecond != clampedFPS {
            view.preferredFramesPerSecond = clampedFPS
        }
        let active = isActive && state.edgeGlow.isEnabled
        let changed = context.coordinator.renderer?.update(
            state: state,
            drawableSize: view.drawableSize,
            scale: view.window?.backingScaleFactor ?? CGFloat(state.safeArea.backingScale)
        ) ?? true
        let continuous = active && state.allowsAmbientMotion && context.coordinator.renderer != nil
        view.enableSetNeedsDisplay = !continuous
        view.isPaused = !continuous
        if !continuous, changed { view.setNeedsDisplay(view.bounds) }
    }

    public static func dismantleNSView(_ view: PassthroughMTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
        coordinator.renderer = nil
    }

    @MainActor public final class Coordinator {
        fileprivate var renderer: EdgeGlowRenderer?
    }
}

public final class PassthroughMTKView: MTKView {
    public override var isOpaque: Bool { false }
    public override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@MainActor
private final class EdgeGlowRenderer: NSObject, MTKViewDelegate {
    private let metal: SharedMetalContext
    private let pipeline: MTLRenderPipelineState
    private let startedAt = CACurrentMediaTime()
    private var uniforms = EdgeGlowUniforms()
    private var allowsMotion = true
    private var invalidation = RenderInvalidation<EdgeGlowSignature>()

    init?(metal: SharedMetalContext) {
        guard let pipeline = metal.pipeline(
            key: "edgeGlow.bgra8.blended",
            shaderResource: "EdgeGlow",
            vertexFunction: "edgeGlowVertex",
            fragmentFunction: "edgeGlowFragment",
            blending: true
        ) else {
            return nil
        }
        self.metal = metal
        self.pipeline = pipeline
    }

    func update(state: VisualizerFrameState, drawableSize: CGSize, scale: CGFloat) -> Bool {
        allowsMotion = state.allowsAmbientMotion
        let changed = invalidation.needsDisplay(for: EdgeGlowSignature(
            drawableSize: drawableSize,
            scale: scale,
            config: state.edgeGlow,
            artworkPalette: state.resolvedArtworkPalette,
            safeArea: state.safeArea,
            allowsMotion: state.allowsAmbientMotion
        ))
        uniforms.viewportSize = SIMD2(Float(drawableSize.width), Float(drawableSize.height))
        uniforms.thickness = Float(state.edgeGlow.thickness)
        uniforms.intensity = state.edgeGlow.isEnabled ? Float(state.edgeGlow.intensity) : 0
        uniforms.audioReactivity = allowsMotion ? Float(state.edgeGlow.audioReactivity) : 0
        uniforms.bass = allowsMotion ? state.audio.bass : 0
        uniforms.onsetPulse = allowsMotion ? state.audio.onsetPulse : 0
        uniforms.rms = allowsMotion ? state.audio.rms : 0
        uniforms.cornerRadius = Float(state.edgeGlow.cornerRadius * scale)
        uniforms.speed = allowsMotion ? Float(state.edgeGlow.speed) : 0
        uniforms.safeAreaTop = Float(state.safeArea.top * scale)
        uniforms.topExclusionWidth = Float(state.safeArea.topExclusionWidth * scale)
        uniforms.safeAreaPadding = 0
        uniforms.animationStyle = switch state.edgeGlow.animationStyle {
        case .flowingGradient: 0
        case .breathingPulse: 1
        case .spectrumWave: 2
        case .auroraDrift: 3
        }
        let colors = MetalEdgeGlowView.resolvedColors(for: state)
        let art = state.resolvedArtworkPalette
        let padded = Array(colors.prefix(4)) + Array(repeating: colors.last ?? art.accent, count: max(0, 4 - colors.count))
        uniforms.colorCount = UInt32(min(4, max(2, colors.count)))
        uniforms.colors.0 = simdColor(padded[0])
        uniforms.colors.1 = simdColor(padded[1])
        uniforms.colors.2 = simdColor(padded[2])
        uniforms.colors.3 = simdColor(padded[3])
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
            encoder.setFragmentBytes(bytes.baseAddress!, length: MemoryLayout<EdgeGlowUniforms>.stride, index: 0)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        if let drawable = view.currentDrawable { buffer.present(drawable) }
        buffer.commit()
    }

    private func simdColor(_ color: LyromorphCore.RGBColor) -> SIMD4<Float> {
        SIMD4(Float(color.red), Float(color.green), Float(color.blue), Float(color.opacity))
    }
}

private struct EdgeGlowSignature: Equatable {
    var drawableSize: CGSize
    var scale: CGFloat
    var config: EdgeGlowConfig
    var artworkPalette: ColorPalette
    var safeArea: DisplaySafeArea
    var allowsMotion: Bool
}
