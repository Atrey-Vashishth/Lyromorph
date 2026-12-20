import AppKit
@preconcurrency import MetalKit
import SwiftUI
import LyromorphCore

private func linearColor(_ color: LyromorphCore.RGBColor) -> SIMD4<Float> {
    SIMD4<Float>(Float(color.red), Float(color.green), Float(color.blue), 1.0)
}

private struct AuroraSignature: Equatable {
    let palette: ColorPalette
    let size: CGSize
    let allowsMotion: Bool
}

struct AuroraMetalView: NSViewRepresentable {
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
                key: "aurora-terrain",
                shaderResource: "AuroraTerrain",
                vertexFunction: "auroraTerrainVertex",
                fragmentFunction: "auroraTerrainFragment",
                blending: false
            )
        }
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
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
        private var uniforms = AuroraTerrainUniforms()
        private var invalidation = RenderInvalidation<AuroraSignature>()

        func update(palette: ColorPalette, audio: AudioEnergySnapshot, size: CGSize, allowsMotion: Bool, time: TimeInterval) -> Bool {
            let changed = invalidation.needsDisplay(for: AuroraSignature(
                palette: palette,
                size: size,
                allowsMotion: allowsMotion
            ))
            uniforms.time = allowsMotion && time.isFinite ? Float(time.truncatingRemainder(dividingBy: 3600)) : 0
            uniforms.bass = allowsMotion ? audio.bass : 0
            uniforms.mid = allowsMotion ? audio.mid : 0
            uniforms.treble = allowsMotion ? audio.treble : 0
            uniforms.rms = allowsMotion ? audio.rms : 0
            uniforms.onset = allowsMotion ? audio.onsetPulse : 0
            uniforms.primary = linearColor(palette.primary)
            uniforms.accent = linearColor(palette.accent)
            uniforms.background = linearColor(palette.deepBackground)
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
            uniforms.viewportSize = SIMD2<Float>(Float(max(1, view.drawableSize.width)), Float(max(1, view.drawableSize.height)))
            encoder.setRenderPipelineState(pipelineState)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<AuroraTerrainUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            commandBuffer.present(drawable)
            commandBuffer.commit()
        }
    }
}
