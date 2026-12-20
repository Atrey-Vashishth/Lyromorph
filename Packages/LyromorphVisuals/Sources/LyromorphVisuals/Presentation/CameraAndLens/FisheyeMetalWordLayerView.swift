import AppKit
import CoreGraphics
@preconcurrency import MetalKit
import SwiftUI
import LyromorphCore

struct FisheyeMetalWordItem: Equatable, Sendable {
    let text: String
    let fontName: String
    let fontSizePoints: Int
    let centerX: Float      // NDC -1...1
    let centerY: Float      // NDC -1...1
    let scale: Float
    let opacity: Float
    let blurRadius: Float
    let isActive: Bool
    let tint: LyromorphCore.RGBColor
}

private struct FisheyeLayerSignature: Equatable {
    let items: [FisheyeMetalWordItem]
    let size: CGSize
}

struct FisheyeMetalWordLayerView: NSViewRepresentable {
    nonisolated static let maximumTextures = 64

    let items: [FisheyeMetalWordItem]
    let allowsMotion: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView()
        if let shared = SharedMetalContext.shared {
            view.device = shared.device
            context.coordinator.configure(shared: shared)
        }
        view.layer?.isOpaque = false
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        view.preferredFramesPerSecond = 60
        view.delegate = context.coordinator
        if context.coordinator.update(items: items, size: view.drawableSize) {
            view.setNeedsDisplay(view.bounds)
        }
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        let changed = context.coordinator.update(items: items, size: view.drawableSize)
        if changed {
            view.setNeedsDisplay(view.bounds)
        }
    }

    static func dismantleNSView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
        coordinator.teardown()
    }

    static func coreTextFontName(for choice: LyricFontChoice) -> String {
        switch choice {
        case .sfPro: "HelveticaNeue-Bold"
        case .sfRounded: "HelveticaNeue-Bold"
        case .newYork: "Georgia-Bold"
        case .helveticaNeue: "HelveticaNeue-Bold"
        case .avenirNext: "AvenirNext-Bold"
        case .futura: "Futura-Bold"
        case .didot: "Didot-Bold"
        }
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        private var device: MTLDevice?
        private var commandQueue: MTLCommandQueue?
        private var pipelineState: MTLRenderPipelineState?
        private var samplerState: MTLSamplerState?
        private let wordCache = CoreTextWordTextureCache(maximumEntries: FisheyeMetalWordLayerView.maximumTextures)
        private var textureCache: [WordTextureKey: MTLTexture] = [:]
        private var textureOrder: [WordTextureKey] = []
        private var items: [FisheyeMetalWordItem] = []
        private var invalidation = RenderInvalidation<FisheyeLayerSignature>()

        func configure(shared: SharedMetalContext) {
            self.device = shared.device
            self.commandQueue = shared.commandQueue
            self.pipelineState = shared.pipeline(
                key: "fisheye-blur",
                shaderResource: "FisheyeBlur",
                vertexFunction: "fisheyeBlurVertex",
                fragmentFunction: "fisheyeBlurFragment",
                blending: true
            )
            let sampler = MTLSamplerDescriptor()
            sampler.minFilter = .linear
            sampler.magFilter = .linear
            sampler.sAddressMode = .clampToEdge
            sampler.tAddressMode = .clampToEdge
            self.samplerState = shared.device.makeSamplerState(descriptor: sampler)
        }

        func teardown() {
            textureCache.removeAll()
            textureOrder.removeAll()
            pipelineState = nil
            samplerState = nil
            commandQueue = nil
            device = nil
        }

        func update(items: [FisheyeMetalWordItem], size: CGSize) -> Bool {
            self.items = items
            return invalidation.needsDisplay(for: FisheyeLayerSignature(items: items, size: size))
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
            view.setNeedsDisplay(view.bounds)
        }

        func draw(in view: MTKView) {
            guard let pipelineState,
                  let commandQueue,
                  let samplerState,
                  let pass = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable,
                  let commandBuffer = commandQueue.makeCommandBuffer(),
                  let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return }

            let drawableW = Float(max(1, view.drawableSize.width))
            let drawableH = Float(max(1, view.drawableSize.height))
            let backingScale = Float(max(1, view.window?.backingScaleFactor ?? 2))

            encoder.setRenderPipelineState(pipelineState)
            encoder.setFragmentSamplerState(samplerState, index: 0)

            // Draw non-active peripheral words first with blur pass, then active word in sharp pass
            let orderedItems = items.filter { !$0.isActive } + items.filter(\.isActive)
            for item in orderedItems {
                let key = WordTextureKey(
                    text: item.text,
                    fontName: item.fontName,
                    fontSizePoints: item.fontSizePoints
                )
                guard let texture = metalTexture(for: key) else { continue }
                let halfW = (Float(texture.width) / drawableW) * item.scale * (backingScale / 2.0)
                let halfH = (Float(texture.height) / drawableH) * item.scale * (backingScale / 2.0)
                let sampleCount: UInt32 = item.isActive || item.blurRadius < 0.05
                    ? 1
                    : UInt32(FisheyeBlurUniforms.maximumBlurSamples)
                let blurRadius: Float = item.isActive ? 0 : item.blurRadius
                var uniforms = FisheyeBlurUniforms(
                    quadRect: SIMD4<Float>(item.centerX, item.centerY, halfW, halfH),
                    texelSize: SIMD2<Float>(1.0 / Float(max(1, texture.width)), 1.0 / Float(max(1, texture.height))),
                    blurRadius: blurRadius,
                    sampleCount: sampleCount,
                    tint: SIMD4<Float>(
                        Float(item.tint.red),
                        Float(item.tint.green),
                        Float(item.tint.blue),
                        max(0, min(1, item.opacity))
                    )
                )
                encoder.setVertexBytes(&uniforms, length: MemoryLayout<FisheyeBlurUniforms>.stride, index: 0)
                encoder.setFragmentBytes(&uniforms, length: MemoryLayout<FisheyeBlurUniforms>.stride, index: 0)
                encoder.setFragmentTexture(texture, index: 0)
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
            }

            encoder.endEncoding()
            commandBuffer.present(drawable)
            commandBuffer.commit()
        }

        private func metalTexture(for key: WordTextureKey) -> MTLTexture? {
            if let cached = textureCache[key] {
                touch(key)
                return cached
            }
            guard let device, let cgImage = wordCache.image(for: key) else { return nil }
            let width = cgImage.width
            let height = cgImage.height
            let bytesPerRow = width * 4
            var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(
                      data: &pixels,
                      width: width,
                      height: height,
                      bitsPerComponent: 8,
                      bytesPerRow: bytesPerRow,
                      space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return nil }
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm,
                width: width,
                height: height,
                mipmapped: false
            )
            descriptor.usage = [.shaderRead]
            guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
            texture.replace(
                region: MTLRegionMake2D(0, 0, width, height),
                mipmapLevel: 0,
                withBytes: pixels,
                bytesPerRow: bytesPerRow
            )
            textureCache[key] = texture
            touch(key)
            while textureOrder.count > FisheyeMetalWordLayerView.maximumTextures {
                let evicted = textureOrder.removeFirst()
                textureCache.removeValue(forKey: evicted)
            }
            return texture
        }

        private func touch(_ key: WordTextureKey) {
            textureOrder.removeAll { $0 == key }
            textureOrder.append(key)
        }
    }
}
