@preconcurrency import MetalKit
import QuartzCore
import SwiftUI
import LyromorphCore

public struct AmbientCanvasView: NSViewRepresentable {
    public var palette: ColorPalette
    public var audio: AudioEnergySnapshot
    public var isActive: Bool
    public var allowsMotion: Bool

    public init(palette: ColorPalette, audio: AudioEnergySnapshot, isActive: Bool = true, allowsMotion: Bool = true) {
        self.palette = palette
        self.audio = audio
        self.isActive = isActive
        self.allowsMotion = allowsMotion
    }

    public func makeCoordinator() -> Coordinator { Coordinator() }
    public func makeNSView(context: Context) -> MTKView {
        let device = MTLCreateSystemDefaultDevice()
        let view = MTKView(frame: .zero, device: device)
        view.preferredFramesPerSecond = 60
        view.enableSetNeedsDisplay = false
        view.isPaused = true
        if let device {
            context.coordinator.renderer = try? AmbientRenderer(device: device)
            view.delegate = context.coordinator.renderer
        }
        return view
    }

    public func updateNSView(_ view: MTKView, context: Context) {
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
        SIMD4<Float>(0.24, 0.48, 0.95, 1),
        SIMD4<Float>(0.45, 0.24, 0.8, 1),
        SIMD4<Float>(0.2, 0.78, 0.95, 1),
        SIMD4<Float>(0.01, 0.01, 0.02, 1)
    )
}

@MainActor
private final class AmbientRenderer: NSObject, MTKViewDelegate {
    private let pipeline: MTLRenderPipelineState
    private let startedAt = CACurrentMediaTime()
    private var uniforms = AmbientUniforms()

    init(device: MTLDevice) throws {
        guard let url = Bundle.module.url(forResource: "AmbientCanvas", withExtension: "metal", subdirectory: "Shaders")
            ?? Bundle.module.url(forResource: "AmbientCanvas", withExtension: "metal") else {
            throw AmbientError.shaderMissing
        }
        let library = try device.makeLibrary(source: String(contentsOf: url, encoding: .utf8), options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "ambientVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "ambientFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    }

    private var allowsMotion = true
    private var invalidation = RenderInvalidation<AmbientSignature>()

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
        uniforms.colors.0 = color(palette.primary)
        uniforms.colors.1 = color(palette.secondary)
        uniforms.colors.2 = color(palette.accent)
        uniforms.colors.3 = color(palette.deepBackground)
        return changed
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange drawableSize: CGSize) {}
    func draw(in view: MTKView) {
        guard let descriptor = view.currentRenderPassDescriptor,
              let queue = view.device?.makeCommandQueue(),
              let buffer = queue.makeCommandBuffer(),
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
}

private struct AmbientSignature: Equatable {
    var palette: ColorPalette
    var size: CGSize
    var allowsMotion: Bool
}

private enum AmbientError: Error { case shaderMissing }
