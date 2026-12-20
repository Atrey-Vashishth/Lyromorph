import AppKit
import CoreGraphics
import ImageIO
import Metal
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import LyromorphVisuals
import LyromorphCore

@MainActor
final class MetalOffscreenRenderTests: XCTestCase {
    private struct AmbientUniformsLocal {
        var viewportSize = SIMD2<Float>(640, 360)
        var time: Float = 2.4
        var bass: Float = 0.65
        var rms: Float = 0.55
        var colors = (
            SIMD4<Float>(0.24, 0.52, 0.98, 1),
            SIMD4<Float>(0.55, 0.25, 0.92, 1),
            SIMD4<Float>(0.18, 0.85, 0.96, 1),
            SIMD4<Float>(0.02, 0.02, 0.05, 1)
        )
    }

    private struct FluidAuraUniformsLocal {
        var viewportSize = SIMD2<Float>(640, 360)
        var time: Float = 1.8
        var bass: Float = 0.65
        var mid: Float = 0.5
        var rms: Float = 0.45
        var onset: Float = 0.55
        var padding: Float = 0
    }

    func testAllSevenMetalShadersRenderRealGPUPixels() throws {
        guard let shared = SharedMetalContext.shared else {
            throw XCTSkip("No Metal device available")
        }
        let exportDir = ProcessInfo.processInfo.environment["LYROMORPH_EXPORT_VISUALS"].map {
            URL(fileURLWithPath: $0, isDirectory: true)
        }
        if let exportDir {
            try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)
        }

        // 1. EdgeGlow notched geometry (855x556 = 1710x1112 / 2, top=37.5, notch=208)
        do {
            let w = 855
            let h = 556
            var u = EdgeGlowUniforms()
            u.viewportSize = SIMD2<Float>(Float(w), Float(h))
            u.time = 1.5
            u.thickness = 0.45
            u.intensity = 1.0
            u.audioReactivity = 0.7
            u.bass = 0.6
            u.onsetPulse = 0.4
            u.rms = 0.5
            u.animationStyle = 0
            u.colorCount = 3
            u.cornerRadius = 18
            u.colors = (
                SIMD4<Float>(0.25, 0.65, 1.0, 1.0),
                SIMD4<Float>(0.85, 0.25, 0.95, 1.0),
                SIMD4<Float>(0.2, 0.95, 0.75, 1.0),
                SIMD4<Float>(0.2, 0.95, 0.75, 1.0)
            )
            u.speed = 1.0
            u.safeAreaTop = 37.5 * 0.5
            u.topExclusionWidth = 208.0 * 0.5
            u.safeAreaPadding = 0

            let pipeline = try XCTUnwrap(shared.pipeline(
                key: "test.edgeGlow",
                shaderResource: "EdgeGlow",
                vertexFunction: "edgeGlowVertex",
                fragmentFunction: "edgeGlowFragment",
                blending: true
            ))
            let (pixels, texture) = try renderFullscreen(shared: shared, pipeline: pipeline, width: w, height: h, uniforms: &u, length: MemoryLayout<EdgeGlowUniforms>.stride)
            XCTAssertGreaterThan(nonZeroAlphaCount(pixels), 5_000, "Notched EdgeGlow must render visible edge pixels")

            // Verify top-center notch region vs bottom-center edge region
            let topMid = alphaAt(pixels, width: w, x: w / 2, y: 2)
            let topBelowNotch = averageAlpha(pixels, width: w, height: h, xRange: (w / 2 - 20)..<(w / 2 + 20), yRange: 14..<26)
            let bottomMid = averageAlpha(pixels, width: w, height: h, xRange: (w / 2 - 20)..<(w / 2 + 20), yRange: (h - 10)..<(h - 2))
            XCTAssertGreaterThan(bottomMid, 120, "Bottom edge glow must be bright")
            XCTAssertGreaterThan(topBelowNotch, Double(topMid) * 0.5, "Glow must contour around top notch")
            if let exportDir { try writePNG(from: texture, to: exportDir.appending(path: "shader_edge_glow_notched.png")) }

            // 1b. Safe-area fallback (no exclusion width)
            u.topExclusionWidth = 0
            let (fbPixels, fbTexture) = try renderFullscreen(shared: shared, pipeline: pipeline, width: w, height: h, uniforms: &u, length: MemoryLayout<EdgeGlowUniforms>.stride)
            XCTAssertGreaterThan(nonZeroAlphaCount(fbPixels), 5_000)
            let fbVeryTop = averageAlpha(fbPixels, width: w, height: h, xRange: (w / 2 - 20)..<(w / 2 + 20), yRange: 0..<3)
            let fbLowered = averageAlpha(fbPixels, width: w, height: h, xRange: (w / 2 - 20)..<(w / 2 + 20), yRange: 16..<26)
            XCTAssertGreaterThan(fbLowered, fbVeryTop, "Fallback must lower top edge below unsafe inset")
            if let exportDir { try writePNG(from: fbTexture, to: exportDir.appending(path: "shader_edge_glow_fallback.png")) }
        }

        // 2. AmbientCanvas
        do {
            var u = AmbientUniformsLocal()
            let pipeline = try XCTUnwrap(shared.pipeline(
                key: "test.ambient",
                shaderResource: "AmbientCanvas",
                vertexFunction: "ambientVertex",
                fragmentFunction: "ambientFragment"
            ))
            let (pixels, texture) = try renderFullscreen(shared: shared, pipeline: pipeline, width: 640, height: 360, uniforms: &u, length: MemoryLayout<AmbientUniformsLocal>.stride)
            XCTAssertGreaterThan(averageLuminance(pixels), 15, "AmbientCanvas must produce visible color field pixels")
            if let exportDir { try writePNG(from: texture, to: exportDir.appending(path: "shader_ambient_canvas.png")) }
        }

        // 3. FluidAura
        do {
            var u = FluidAuraUniformsLocal()
            let pipeline = try XCTUnwrap(shared.pipeline(
                key: "test.fluidAura",
                shaderResource: "FluidAura",
                vertexFunction: "fluidAuraVertex",
                fragmentFunction: "fluidAuraFragment"
            ))
            let (pixels, texture) = try renderFullscreen(shared: shared, pipeline: pipeline, width: 640, height: 360, uniforms: &u, length: MemoryLayout<FluidAuraUniformsLocal>.stride)
            XCTAssertGreaterThan(averageLuminance(pixels), 10, "FluidAura must produce visible monochrome ring/core pixels")
            if let exportDir { try writePNG(from: texture, to: exportDir.appending(path: "shader_fluid_aura.png")) }
        }

        // 4. AuroraTerrain
        do {
            var u = AuroraTerrainUniforms()
            u.viewportSize = SIMD2<Float>(640, 360)
            u.time = 2.0
            u.bass = 0.7
            u.mid = 0.5
            u.treble = 0.6
            u.rms = 0.55
            u.onset = 0.4
            let pipeline = try XCTUnwrap(shared.pipeline(
                key: "test.aurora",
                shaderResource: "AuroraTerrain",
                vertexFunction: "auroraTerrainVertex",
                fragmentFunction: "auroraTerrainFragment"
            ))
            let (pixels, texture) = try renderFullscreen(shared: shared, pipeline: pipeline, width: 640, height: 360, uniforms: &u, length: MemoryLayout<AuroraTerrainUniforms>.stride)
            XCTAssertGreaterThan(averageLuminance(pixels), 12, "AuroraTerrain must produce visible aurora pixels")
            if let exportDir { try writePNG(from: texture, to: exportDir.appending(path: "shader_aurora_terrain.png")) }
        }

        // 5. VoxelSpectrum (512 instanced bars <= 4,096)
        do {
            let w = 640
            let h = 360
            var u = VoxelSpectrumUniforms()
            u.viewportSize = SIMD2<Float>(Float(w), Float(h))
            u.time = 1.4
            u.bass = 0.7
            u.onset = 0.5
            u.columns = 32
            u.rows = 16
            let ramp = (0..<32).map { Float(0.2 + 0.8 * abs(sin(Double($0) * 0.25))) }
            u.bands = SpectrumUniformPacker.packTuple(bands: ramp)

            let pipeline = try XCTUnwrap(shared.pipeline(
                key: "test.voxel",
                shaderResource: "VoxelSpectrum",
                vertexFunction: "voxelSpectrumVertex",
                fragmentFunction: "voxelSpectrumFragment",
                blending: true
            ))
            let texture = makeRenderTarget(device: shared.device, width: w, height: h)
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = texture
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)

            let cb = try XCTUnwrap(shared.commandQueue.makeCommandBuffer())
            let enc = try XCTUnwrap(cb.makeRenderCommandEncoder(descriptor: pass))
            enc.setRenderPipelineState(pipeline)
            enc.setVertexBytes(&u, length: MemoryLayout<VoxelSpectrumUniforms>.stride, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: 32 * 16)
            enc.endEncoding()
            cb.commit()
            cb.waitUntilCompleted()
            XCTAssertEqual(cb.status, .completed)

            let pixels = readBytes(texture)
            let lowerHalf = averageLuminance(pixels, width: w, height: h, yRange: (h / 2)..<h)
            XCTAssertGreaterThan(lowerHalf, 8, "VoxelSpectrum must render instanced bars in lower half")
            if let exportDir { try writePNG(from: texture, to: exportDir.appending(path: "shader_voxel_spectrum.png")) }
        }

        // 6. RidgelineWaves (12 ridges)
        do {
            var u = RidgelineWavesUniforms()
            u.viewportSize = SIMD2<Float>(640, 360)
            u.time = 1.2
            u.bass = 0.8
            u.rms = 0.7
            u.ridgeCount = 12
            let bell = (0..<32).map { Float(exp(-pow((Double($0) - 10.0) / 8.0, 2.0))) }
            u.bands = SpectrumUniformPacker.packTuple(bands: bell)
            let pipeline = try XCTUnwrap(shared.pipeline(
                key: "test.ridgeline",
                shaderResource: "RidgelineWaves",
                vertexFunction: "ridgelineWavesVertex",
                fragmentFunction: "ridgelineWavesFragment"
            ))
            let (pixels, texture) = try renderFullscreen(shared: shared, pipeline: pipeline, width: 640, height: 360, uniforms: &u, length: MemoryLayout<RidgelineWavesUniforms>.stride)
            XCTAssertGreaterThan(averageLuminance(pixels), 2, "RidgelineWaves must render white ridge lines on black")
            if let exportDir { try writePNG(from: texture, to: exportDir.appending(path: "shader_ridgeline_waves.png")) }
        }

        // 7. FisheyeBlur (real CoreText rasterized word texture, sharp vs 12-sample blur)
        do {
            let cache = CoreTextWordTextureCache(maximumEntries: 4)
            let cgWord = try XCTUnwrap(cache.image(for: WordTextureKey(text: "Lyromorph", fontName: "HelveticaNeue-Bold", fontSizePoints: 64)))
            let wordTex = try makeTexture(device: shared.device, from: cgWord)
            let samplerDesc = MTLSamplerDescriptor()
            samplerDesc.minFilter = .linear
            samplerDesc.magFilter = .linear
            samplerDesc.sAddressMode = .clampToEdge
            samplerDesc.tAddressMode = .clampToEdge
            let sampler = try XCTUnwrap(shared.device.makeSamplerState(descriptor: samplerDesc))
            let pipeline = try XCTUnwrap(shared.pipeline(
                key: "test.fisheye",
                shaderResource: "FisheyeBlur",
                vertexFunction: "fisheyeBlurVertex",
                fragmentFunction: "fisheyeBlurFragment",
                blending: true
            ))

            let sharpTex = try renderWord(shared: shared, pipeline: pipeline, sampler: sampler, wordTex: wordTex, blurRadius: 0, sampleCount: 1)
            let blurTex = try renderWord(shared: shared, pipeline: pipeline, sampler: sampler, wordTex: wordTex, blurRadius: 5.0, sampleCount: 12)
            let sharpCount = nonZeroAlphaCount(readBytes(sharpTex))
            let blurCount = nonZeroAlphaCount(readBytes(blurTex))
            XCTAssertGreaterThan(sharpCount, 500, "Sharp CoreText GPU word pass must render visible pixels")
            XCTAssertGreaterThan(blurCount, sharpCount, "12-sample blurred pass must spread over more alpha pixels than sharp pass")
            if let exportDir {
                try writePNG(from: sharpTex, to: exportDir.appending(path: "shader_fisheye_sharp.png"))
                try writePNG(from: blurTex, to: exportDir.appending(path: "shader_fisheye_blur.png"))
            }
        }
    }

    func testExportStyleAndBackgroundContactSheetsWhenRequested() throws {
        guard let rawDir = ProcessInfo.processInfo.environment["LYROMORPH_EXPORT_VISUALS"] else {
            return
        }
        let exportDir = URL(fileURLWithPath: rawDir, isDirectory: true)
        try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)

        let artData = makeSyntheticArtworkPNG(width: 256, height: 256)
        let artworkTrack = TrackMetadata(
            persistentID: "audit-track",
            title: "Midnight Echo",
            artist: "Lyromorph Studio",
            album: "Visual Audit",
            duration: 180,
            artworkData: artData
        )
        var fixture = VisualizerFrameState.presentationFixture(position: 0.6, viewport: ViewportSize(width: 640, height: 360))
        fixture.playback = PlaybackSnapshot(track: artworkTrack, state: .playing, position: 0.6, duration: 180, sampledAt: 0.6)
        fixture.audio = AudioEnergySnapshot(
            bass: 0.65, mid: 0.5, treble: 0.45, rms: 0.55, onsetPulse: 0.5,
            isFallbackAmbient: false, sampledAt: 0.6,
            spectrumBands: (0..<32).map { Float(0.15 + 0.85 * abs(sin(Double($0) * 0.25))) }
        )

        // Contact sheets of all 46 themes in landscape (matching tile viewport 320x180)
        var sheetFixture = fixture
        sheetFixture.viewport = ViewportSize(width: 320, height: 180)
        sheetFixture.allowsAmbientMotion = false
        sheetFixture.edgeGlow.isEnabled = false
        let allThemes = PresentationCatalog.availableSections.flatMap(\.themes)
        let pageSize = 16
        for page in stride(from: 0, to: allThemes.count, by: pageSize) {
            let slice = Array(allThemes[page..<min(allThemes.count, page + pageSize)])
            let sheet = VStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(0..<4, id: \.self) { col in
                            let idx = row * 4 + col
                            if idx < slice.count {
                                let theme = slice[idx]
                                VStack(spacing: 2) {
                                    self.pureThemePreview(theme: theme, state: sheetFixture)
                                        .frame(width: 320, height: 180)
                                        .background(Color(red: 0.05, green: 0.06, blue: 0.1))
                                        .clipped()
                                    Text(theme.displayName)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(.white)
                                }
                            } else {
                                Color.clear.frame(width: 320, height: 196)
                            }
                        }
                    }
                }
            }
            .padding(12)
            .background(Color(white: 0.08))
            let img = try XCTUnwrap(ImageRenderer(content: sheet).cgImage)
            try writeCGImagePNG(img, to: exportDir.appending(path: "styles_landscape_page_\(page / pageSize + 1).png"))
        }

        // Portrait contact sheet for new/key styles (matching tile viewport 180x320)
        var portraitFixture = sheetFixture
        portraitFixture.viewport = ViewportSize(width: 180, height: 320)
        let portraitStyles: [VisualizerThemeKind] = [
            .constellation, .styleStrip, .styleBranches, .styleHalo,
            .styleReticle, .styleVisual, .styleCodestyle, .styleCodestyleVisual,
            .styleNativeDesign, .styleNativeDesignNotes, .styleNativeDesignMail, .styleNativeDesignNotifications,
            .styleAmbientLockScreen, .styleFisheye, .styleFisheyeVisual, .messagesMap
        ]
        let portraitSheet = VStack(spacing: 8) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<8, id: \.self) { col in
                        let idx = row * 8 + col
                        if idx < portraitStyles.count {
                            let theme = portraitStyles[idx]
                            VStack(spacing: 2) {
                                self.pureThemePreview(theme: theme, state: portraitFixture)
                                    .frame(width: 180, height: 320)
                                    .background(Color(red: 0.05, green: 0.06, blue: 0.1))
                                    .clipped()
                                Text(theme.displayName)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(Color(white: 0.08))
        let pImg = try XCTUnwrap(ImageRenderer(content: portraitSheet).cgImage)
        try writeCGImagePNG(pImg, to: exportDir.appending(path: "styles_portrait_sheet.png"))

        // Universal backgrounds sheet
        let bgSheet = HStack(spacing: 12) {
            ForEach(BackgroundMode.allCases, id: \.self) { mode in
                var bgState = fixture
                bgState.backgroundMode = mode
                bgState.allowsAmbientMotion = false
                return VStack(spacing: 4) {
                    UniversalBackgroundView(state: bgState, isActive: true)
                        .frame(width: 320, height: 180)
                        .clipped()
                    Text(mode.displayName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .padding(12)
        .background(Color(white: 0.08))
        let bgImg = try XCTUnwrap(ImageRenderer(content: bgSheet).cgImage)
        try writeCGImagePNG(bgImg, to: exportDir.appending(path: "backgrounds_sheet.png"))

        // VisualSettingsPanel preview
        let settingsView = VisualSettingsPanel(
            settings: .constant(AppSettings()),
            onTestLyrics: {},
            onAdvancedSettings: {}
        )
        .frame(width: 320)
        .padding(16)
        .background(Color(white: 0.12))
        if let settingsImg = ImageRenderer(content: settingsView).cgImage {
            try writeCGImagePNG(settingsImg, to: exportDir.appending(path: "ui_visual_settings_panel.png"))
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func pureThemePreview(theme: VisualizerThemeKind, state: VisualizerFrameState) -> some View {
        switch theme {
        case .constellation:
            ConstellationThemeView(state: state)
        case .kineticTypography:
            KineticTypographyThemeView(state: state)
        case .messagesMap:
            MessagesMapThemeView(state: state)
        case .minimalCanvas:
            MinimalCanvasThemeView(state: state, backdropMode: .constant(.pureBlack))
        default:
            LyricPresentationView(style: theme, state: state)
        }
    }

    private func makeRenderTarget(device: MTLDevice, width: Int, height: Int) -> MTLTexture {
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .shared
        return device.makeTexture(descriptor: desc)!
    }

    private func renderFullscreen<U>(
        shared: SharedMetalContext,
        pipeline: MTLRenderPipelineState,
        width: Int,
        height: Int,
        uniforms: inout U,
        length: Int
    ) throws -> ([UInt8], MTLTexture) {
        let texture = makeRenderTarget(device: shared.device, width: width, height: height)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)

        let cb = try XCTUnwrap(shared.commandQueue.makeCommandBuffer())
        let enc = try XCTUnwrap(cb.makeRenderCommandEncoder(descriptor: pass))
        enc.setRenderPipelineState(pipeline)
        withUnsafeBytes(of: &uniforms) { raw in
            enc.setFragmentBytes(raw.baseAddress!, length: length, index: 0)
        }
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
        cb.commit()
        cb.waitUntilCompleted()
        XCTAssertEqual(cb.status, .completed)
        return (readBytes(texture), texture)
    }

    private func renderWord(
        shared: SharedMetalContext,
        pipeline: MTLRenderPipelineState,
        sampler: MTLSamplerState,
        wordTex: MTLTexture,
        blurRadius: Float,
        sampleCount: UInt32
    ) throws -> MTLTexture {
        let w = 512
        let h = 192
        let target = makeRenderTarget(device: shared.device, width: w, height: h)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)

        var u = FisheyeBlurUniforms(
            quadRect: SIMD4<Float>(0, 0, 0.72, 0.55),
            texelSize: SIMD2<Float>(1.0 / Float(wordTex.width), 1.0 / Float(wordTex.height)),
            blurRadius: blurRadius,
            sampleCount: sampleCount,
            tint: SIMD4<Float>(1, 1, 1, 1)
        )
        let cb = try XCTUnwrap(shared.commandQueue.makeCommandBuffer())
        let enc = try XCTUnwrap(cb.makeRenderCommandEncoder(descriptor: pass))
        enc.setRenderPipelineState(pipeline)
        enc.setVertexBytes(&u, length: MemoryLayout<FisheyeBlurUniforms>.stride, index: 0)
        enc.setFragmentBytes(&u, length: MemoryLayout<FisheyeBlurUniforms>.stride, index: 0)
        enc.setFragmentTexture(wordTex, index: 0)
        enc.setFragmentSamplerState(sampler, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        enc.endEncoding()
        cb.commit()
        cb.waitUntilCompleted()
        XCTAssertEqual(cb.status, .completed)
        return target
    }

    private func makeTexture(device: MTLDevice, from image: CGImage) throws -> MTLTexture {
        let w = image.width
        let h = image.height
        let bpr = w * 4
        var bytes = [UInt8](repeating: 0, count: bpr * h)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = try XCTUnwrap(CGContext(
            data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: bpr,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false)
        desc.usage = [.shaderRead]
        let tex = try XCTUnwrap(device.makeTexture(descriptor: desc))
        tex.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: bytes, bytesPerRow: bpr)
        return tex
    }

    private func readBytes(_ texture: MTLTexture) -> [UInt8] {
        let bpr = texture.width * 4
        var bytes = [UInt8](repeating: 0, count: bpr * texture.height)
        texture.getBytes(&bytes, bytesPerRow: bpr, from: MTLRegionMake2D(0, 0, texture.width, texture.height), mipmapLevel: 0)
        return bytes
    }

    private func alphaAt(_ pixels: [UInt8], width: Int, x: Int, y: Int) -> UInt8 {
        pixels[(y * width + x) * 4 + 3]
    }

    private func averageAlpha(_ pixels: [UInt8], width: Int, height: Int, xRange: Range<Int>, yRange: Range<Int>) -> Double {
        var sum = 0.0
        var count = 0.0
        for y in yRange where y >= 0 && y < height {
            for x in xRange where x >= 0 && x < width {
                sum += Double(pixels[(y * width + x) * 4 + 3])
                count += 1
            }
        }
        return count > 0 ? sum / count : 0
    }

    private func nonZeroAlphaCount(_ pixels: [UInt8]) -> Int {
        var count = 0
        var i = 3
        while i < pixels.count {
            if pixels[i] > 5 { count += 1 }
            i += 4
        }
        return count
    }

    private func averageLuminance(_ pixels: [UInt8]) -> Double {
        var sum = 0.0
        let count = pixels.count / 4
        var i = 0
        while i + 2 < pixels.count {
            sum += Double(pixels[i + 2]) * 0.299 + Double(pixels[i + 1]) * 0.587 + Double(pixels[i]) * 0.114
            i += 4
        }
        return count > 0 ? sum / Double(count) : 0
    }

    private func averageLuminance(_ pixels: [UInt8], width: Int, height: Int, yRange: Range<Int>) -> Double {
        var sum = 0.0
        var count = 0.0
        for y in yRange where y >= 0 && y < height {
            for x in 0..<width {
                let i = (y * width + x) * 4
                sum += Double(pixels[i + 2]) * 0.299 + Double(pixels[i + 1]) * 0.587 + Double(pixels[i]) * 0.114
                count += 1
            }
        }
        return count > 0 ? sum / count : 0
    }

    private func writePNG(from texture: MTLTexture, to url: URL) throws {
        let w = texture.width
        let h = texture.height
        let bpr = w * 4
        var bgra = readBytes(texture)
        // Convert BGRA -> RGBA for CGImage
        var i = 0
        while i + 3 < bgra.count {
            bgra.swapAt(i, i + 2)
            i += 4
        }
        let provider = try XCTUnwrap(CGDataProvider(data: Data(bgra) as CFData))
        let cgImage = try XCTUnwrap(CGImage(
            width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bpr,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        ))
        try writeCGImagePNG(cgImage, to: url)
    }

    private func writeCGImagePNG(_ image: CGImage, to url: URL) throws {
        let dest = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest), "Failed to write PNG to \(url.path)")
    }

    private func makeSyntheticArtworkPNG(width: Int, height: Int) -> Data? {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let colors = [
            CGColor(red: 0.12, green: 0.25, blue: 0.78, alpha: 1),
            CGColor(red: 0.68, green: 0.16, blue: 0.62, alpha: 1),
            CGColor(red: 0.98, green: 0.56, blue: 0.22, alpha: 1)
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.55, 1]) {
            ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: width, y: height), options: [])
        }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
        ctx.fillEllipse(in: CGRect(x: width / 4, y: height / 4, width: width / 2, height: height / 2))
        guard let image = ctx.makeImage() else { return nil }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }
}
