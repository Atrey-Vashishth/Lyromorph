import XCTest
import SwiftUI
@testable import LyromorphVisuals
import LyromorphCore

final class SpectrumShaderTests: XCTestCase {
    func testShaderUniformStridesAndCapsMatchMetal() {
        XCTAssertEqual(MemoryLayout<AuroraTerrainUniforms>.stride, 80)
        XCTAssertEqual(MemoryLayout<VoxelSpectrumUniforms>.stride, 208)
        XCTAssertEqual(MemoryLayout<RidgelineWavesUniforms>.stride, 176)
        XCTAssertLessThanOrEqual(VoxelMetalView.maxInstances, 4_096)
        XCTAssertEqual(RidgelineMetalView.ridgeCount, 12)
        XCTAssertEqual(FisheyeBlurUniforms.maximumBlurSamples, 12)
        XCTAssertEqual(MemoryLayout<FisheyeBlurUniforms>.stride, 48)
    }

    func testSpectrumMappingClampsAndFillsThirtyTwoBands() {
        let short = SpectrumUniformPacker.pack(bands: [-0.5, 0.4, .nan, 2.0])
        XCTAssertEqual(short.count, 32)
        XCTAssertEqual(short[0], 0)
        XCTAssertEqual(short[1], 0.4, accuracy: 0.0001)
        XCTAssertEqual(short[2], 0)
        XCTAssertEqual(short[3], 1)
        XCTAssertEqual(short[31], 0)
    }

    @MainActor
    func testNewMetalShadersCompileViaSharedContextWhenAvailable() {
        guard let context = SharedMetalContext.shared else {
            return
        }
        XCTAssertNotNil(context.pipeline(
            key: "aurora-terrain-test",
            shaderResource: "AuroraTerrain",
            vertexFunction: "auroraTerrainVertex",
            fragmentFunction: "auroraTerrainFragment",
            blending: false
        ))
        XCTAssertNotNil(context.pipeline(
            key: "voxel-spectrum-test",
            shaderResource: "VoxelSpectrum",
            vertexFunction: "voxelSpectrumVertex",
            fragmentFunction: "voxelSpectrumFragment",
            blending: true
        ))
        XCTAssertNotNil(context.pipeline(
            key: "ridgeline-waves-test",
            shaderResource: "RidgelineWaves",
            vertexFunction: "ridgelineWavesVertex",
            fragmentFunction: "ridgelineWavesFragment",
            blending: false
        ))
        XCTAssertNotNil(context.pipeline(
            key: "fisheye-blur-test",
            shaderResource: "FisheyeBlur",
            vertexFunction: "fisheyeBlurVertex",
            fragmentFunction: "fisheyeBlurFragment",
            blending: true
        ))
    }

    @MainActor
    func testSpectrumStylesRenderInReducedAndNormalMotion() {
        for style in [VisualizerThemeKind.styleVisual, .styleCodestyle, .styleCodestyleVisual] {
            for motion in [true, false] {
                var state = VisualizerFrameState.presentationFixture(position: 0.5, allowsAmbientMotion: motion)
                state.audio = AudioEnergySnapshot(
                    bass: 0.5,
                    mid: 0.4,
                    treble: 0.3,
                    rms: 0.45,
                    onsetPulse: 0.6,
                    isFallbackAmbient: false,
                    sampledAt: 0.5,
                    spectrumBands: (0..<32).map { Float($0) / 31.0 }
                )
                let renderer = ImageRenderer(
                    content: LyricPresentationView(style: style, state: state).frame(width: 640, height: 360)
                )
                XCTAssertNotNil(renderer.cgImage, "\(style.rawValue) motion=\(motion)")
            }
        }
    }
}
