import Foundation
import Metal

@MainActor
public final class SharedMetalContext {
    public static let shared: SharedMetalContext? = {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else {
            return nil
        }
        return SharedMetalContext(device: device, commandQueue: queue)
    }()

    public let device: MTLDevice
    public let commandQueue: MTLCommandQueue
    private var pipelineCache: [String: MTLRenderPipelineState] = [:]
    private var libraryCache: [String: MTLLibrary] = [:]

    private init(device: MTLDevice, commandQueue: MTLCommandQueue) {
        self.device = device
        self.commandQueue = commandQueue
    }

    public func library(named resourceName: String) -> MTLLibrary? {
        if let cached = libraryCache[resourceName] {
            return cached
        }
        guard let url = Bundle.module.url(forResource: resourceName, withExtension: "metal", subdirectory: "Shaders")
            ?? Bundle.module.url(forResource: resourceName, withExtension: "metal"),
              let source = try? String(contentsOf: url, encoding: .utf8),
              let library = try? device.makeLibrary(source: source, options: nil) else {
            return nil
        }
        libraryCache[resourceName] = library
        return library
    }

    public func pipeline(
        key: String,
        shaderResource: String,
        vertexFunction: String,
        fragmentFunction: String,
        pixelFormat: MTLPixelFormat = .bgra8Unorm,
        blending: Bool = false
    ) -> MTLRenderPipelineState? {
        if let cached = pipelineCache[key] {
            return cached
        }
        guard let lib = library(named: shaderResource),
              let vertex = lib.makeFunction(name: vertexFunction),
              let fragment = lib.makeFunction(name: fragmentFunction) else {
            return nil
        }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertex
        descriptor.fragmentFunction = fragment
        let attachment = descriptor.colorAttachments[0]!
        attachment.pixelFormat = pixelFormat
        if blending {
            attachment.isBlendingEnabled = true
            attachment.sourceRGBBlendFactor = .sourceAlpha
            attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
            attachment.sourceAlphaBlendFactor = .one
            attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        }
        guard let state = try? device.makeRenderPipelineState(descriptor: descriptor) else {
            return nil
        }
        pipelineCache[key] = state
        return state
    }
}
