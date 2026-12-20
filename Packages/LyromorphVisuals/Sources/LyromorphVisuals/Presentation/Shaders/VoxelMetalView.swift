import AppKit
@preconcurrency import MetalKit
import SwiftUI
import LyromorphCore

private struct VoxelSignature: Equatable {
    let palette: ColorPalette
    let size: CGSize
    let allowsMotion: Bool
}

struct VoxelMetalView: NSViewRepresentable {
    nonisolated static let maxInstances = 4_096
    nonisolated static let defaultColumns = 32
    nonisolated static let defaultRows = 16

    var palette: ColorPalette
    var audio: AudioEnergySnapshot
    var allowsMotion: Bool
    var time: TimeInterval
    var targetFPS: Int = 60

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        if let shared = SharedMetalContext.shared {
            view.device = shared.device
            context.coordinator.commandQueue = shared.commandQueue
            context.coordinator.pipelineState = shared.pipeline(
                key: "voxel-spectrum",
                shaderResource: "VoxelSpectrum",
                vertexFunction: "voxelSpectrumVertex",
                fragmentFunction: "voxelSpectrumFragment",
                blending: true
            )
        }
        view.layer?.isOpaque = false
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.isPaused = !allowsMotion
        view.enableSetNeedsDisplay = !allowsMotion
        view.preferredFramesPerSecond = MetalFramePacing.clampedFPS(targetFPS)
        view.delegate = context.coordinator
        _ = context.coordinator.update(palette: palette, audio: audio, size: view.drawableSize, allowsMotion: allowsMotion, time: time)
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        let clampedFPS = MetalFramePacing.clampedFPS(targetFPS)
        if view.preferredFramesPerSecond != clampedFPS {
            view.preferredFramesPerSecond = clampedFPS
        }
        let changed = context.coordinator.update(
            palette: palette,
            audio: audio,
            size: view.drawableSize,
            allowsMotion: allowsMotion,
            time: time
        )
        let continuous = allowsMotion && context.coordinator.pipelineState != nil
        view.isPaused = !continuous
        view.enableSetNeedsDisplay = !continuous
        if !continuous, changed { view.setNeedsDisplay(view.bounds) }
    }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
        coordinator.commandQueue = nil
        coordinator.pipelineState = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        var commandQueue: MTLCommandQueue?
        var pipelineState: MTLRenderPipelineState?
        private var uniforms = VoxelSpectrumUniforms()
        private var invalidation = RenderInvalidation<VoxelSignature>()

        func update(palette: ColorPalette, audio: AudioEnergySnapshot, size: CGSize, allowsMotion: Bool, time: TimeInterval) -> Bool {
            let changed = invalidation.needsDisplay(for: VoxelSignature(
                palette: palette,
                size: size,
                allowsMotion: allowsMotion
            ))
            uniforms.columns = UInt32(VoxelMetalView.defaultColumns)
            uniforms.rows = UInt32(VoxelMetalView.defaultRows)
            uniforms.time = allowsMotion && time.isFinite ? Float(time.truncatingRemainder(dividingBy: 3600)) : 0
            uniforms.bass = allowsMotion ? audio.bass : 0
            uniforms.onset = allowsMotion ? audio.onsetPulse : 0
            uniforms.primary = SIMD4<Float>(Float(palette.primary.red), Float(palette.primary.green), Float(palette.primary.blue), 1)
            uniforms.accent = SIMD4<Float>(Float(palette.accent.red), Float(palette.accent.green), Float(palette.accent.blue), 1)
            uniforms.highlight = SIMD4<Float>(Float(palette.highlight.red), Float(palette.highlight.green), Float(palette.highlight.blue), 1)
            uniforms.bands = allowsMotion
                ? SpectrumUniformPacker.packTuple(bands: audio.spectrumBands)
                : (.zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero)
            return changed
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            uniforms.viewportSize = SIMD2<Float>(Float(max(1, size.width)), Float(max(1, size.height)))
        }

        func draw(in view: MTKView) {
            guard let pipelineState,
                  let commandQueue,
                  let pass = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable,
                  let commandBuffer = commandQueue.makeCommandBuffer(),
                  let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return }
            let instanceCount = min(VoxelMetalView.maxInstances, Int(uniforms.columns) * Int(uniforms.rows))
            uniforms.viewportSize = SIMD2<Float>(Float(max(1, view.drawableSize.width)), Float(max(1, view.drawableSize.height)))
            encoder.setRenderPipelineState(pipelineState)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<VoxelSpectrumUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: instanceCount)
            encoder.endEncoding()
            commandBuffer.present(drawable)
            commandBuffer.commit()
        }
    }
}
