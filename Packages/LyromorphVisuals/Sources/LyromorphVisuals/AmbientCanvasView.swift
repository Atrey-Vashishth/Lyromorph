@preconcurrency import MetalKit
import QuartzCore
import SwiftUI
import LyromorphCore

public struct AmbientCanvasView: NSViewRepresentable {
    public var palette: ColorPalette
    public var audio: AudioEnergySnapshot
    public var isActive: Bool
    public var allowsMotion: Bool
    public var targetFPS: Int

    public init(palette: ColorPalette, audio: AudioEnergySnapshot, isActive: Bool = true, allowsMotion: Bool = true, targetFPS: Int = 60) {
        self.palette = palette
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
        if let metal, let renderer = AmbientRenderer(metal: metal) {
            _ = renderer.update(
                palette: palette,
                audio: audio,
                size: view.drawableSize,
                allowsMotion: allowsMotion
            )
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
            palette: palette,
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

    @MainActor public final class Coordinator { fileprivate var renderer: AmbientRenderer? }
}

private struct AmbientUniforms {
    var viewportSize = SIMD2<Float>(1_440, 900)
    var time: Float = 0
    var bass: Float = 0
    var rms: Float = 0
    var colors = (
        SIMD4<Float>(0.24, 0.24, 0.25, 1),
        SIMD4<Float>(0.15, 0.15, 0.16, 1),
        SIMD4<Float>(0.32, 0.32, 0.34, 1),
        SIMD4<Float>(0.035, 0.035, 0.038, 1)
    )
}

@MainActor
private final class AmbientRenderer: NSObject, MTKViewDelegate {
    private let metal: SharedMetalContext
    private let pipeline: MTLRenderPipelineState
    private let startedAt = CACurrentMediaTime()
    private var uniforms = AmbientUniforms()
    private var allowsMotion = true
    private var invalidation = RenderInvalidation<AmbientSignature>()

    init?(metal: SharedMetalContext) {
        guard let pipeline = metal.pipeline(
            key: "ambientCanvas.bgra8",
            shaderResource: "AmbientCanvas",
            vertexFunction: "ambientVertex",
            fragmentFunction: "ambientFragment"
        ) else {
            return nil
        }
        self.metal = metal
        self.pipeline = pipeline
    }

    func update(palette: ColorPalette, audio: AudioEnergySnapshot, size: CGSize, allowsMotion: Bool) -> Bool {
        self.allowsMotion = allowsMotion
        let changed = invalidation.needsDisplay(for: AmbientSignature(
            palette: palette,
            size: size,
            allowsMotion: allowsMotion
        ))
        uniforms.viewportSize = SIMD2(Float(size.width), Float(size.height))
        uniforms.bass = allowsMotion ? audio.bass : 0
        uniforms.rms = allowsMotion ? audio.rms : 0
        uniforms.colors.0 = backdropColor(palette.primary, maxLuminance: 0.36)
        uniforms.colors.1 = backdropColor(palette.secondary, maxLuminance: 0.30)
        uniforms.colors.2 = backdropColor(palette.accent, maxLuminance: 0.42)
        uniforms.colors.3 = color(palette.deepBackground)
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
            encoder.setFragmentBytes(bytes.baseAddress!, length: MemoryLayout<AmbientUniforms>.stride, index: 0)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        if let drawable = view.currentDrawable { buffer.present(drawable) }
        buffer.commit()
    }

    private func color(_ value: LyromorphCore.RGBColor) -> SIMD4<Float> {
        SIMD4(Float(value.red), Float(value.green), Float(value.blue), 1)
    }

    private func backdropColor(_ value: LyromorphCore.RGBColor, maxLuminance: Double) -> SIMD4<Float> {
        let luminance = 0.2126 * value.red + 0.7152 * value.green + 0.0722 * value.blue
        guard luminance > maxLuminance else { return color(value) }
        let scale = maxLuminance / luminance
        return SIMD4(Float(value.red * scale), Float(value.green * scale), Float(value.blue * scale), 1)
    }
}

private struct AmbientSignature: Equatable {
    var palette: ColorPalette
    var size: CGSize
    var allowsMotion: Bool
}
