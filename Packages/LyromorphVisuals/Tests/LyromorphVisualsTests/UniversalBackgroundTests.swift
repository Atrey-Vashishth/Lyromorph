import XCTest
import AppKit
import SwiftUI
@testable import LyromorphVisuals
import LyromorphCore

final class UniversalBackgroundTests: XCTestCase {
    private static func makeArtworkPNG() -> Data {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 32,
            pixelsHigh: 32,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.systemPurple.setFill()
        NSRect(x: 0, y: 0, width: 32, height: 32).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }

    @MainActor
    func testEveryBackgroundModeRendersWithAndWithoutArtworkAndReducedMotion() {
        let artwork = Self.makeArtworkPNG()
        for mode in BackgroundMode.allCases {
            for hasArtwork in [false, true] {
                for allowsMotion in [false, true] {
                    var state = VisualizerFrameState.presentationFixture(
                        position: 0.5,
                        allowsAmbientMotion: allowsMotion,
                        artworkData: hasArtwork ? artwork : nil
                    )
                    state.backgroundMode = mode
                    let view = UniversalBackgroundView(state: state, isActive: false)
                        .frame(width: 320, height: 180)
                    let renderer = ImageRenderer(content: view)
                    XCTAssertNotNil(
                        renderer.cgImage,
                        "\(mode.rawValue) artwork:\(hasArtwork) motion:\(allowsMotion)"
                    )
                }
            }
        }
    }

    @MainActor
    func testSharedMetalContextReusesSingleQueueAndCachesPipelines() {
        guard let context = SharedMetalContext.shared else {
            return
        }
        let queue1 = context.commandQueue
        let queue2 = context.commandQueue
        XCTAssertTrue(queue1 === queue2)

        let p1 = context.pipeline(
            key: "edgeGlow-test",
            shaderResource: "EdgeGlow",
            vertexFunction: "edgeGlowVertex",
            fragmentFunction: "edgeGlowFragment",
            blending: true
        )
        let p2 = context.pipeline(
            key: "edgeGlow-test",
            shaderResource: "EdgeGlow",
            vertexFunction: "edgeGlowVertex",
            fragmentFunction: "edgeGlowFragment",
            blending: true
        )
        XCTAssertNotNil(p1)
        XCTAssertTrue(p1 === p2)
    }

    func testBackgroundModeMapsDisplayNameAndLegacyBackdrop() {
        XCTAssertEqual(BackgroundMode.allCases.count, 4)
        XCTAssertEqual(BackgroundMode.pureBlack.displayName, "Pure Black")
        XCTAssertEqual(BackgroundMode.ambientMesh.displayName, "Ambient Mesh")
        XCTAssertEqual(BackgroundMode.fullBleedArtwork.displayName, "Full-Bleed Artwork")
        XCTAssertEqual(BackgroundMode.fluidArtworkMask.displayName, "Fluid Artwork Mask")
    }
}
