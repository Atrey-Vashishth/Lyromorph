import XCTest
import SwiftUI
@testable import LyromorphVisuals
import LyromorphCore

final class FisheyeSpringAndCacheTests: XCTestCase {
    func testSpringEngineIsPureAcrossForwardAndBackwardSeeks() {
        let forward = FisheyeSpringEngine.sample(
            normalizedX: 0.3,
            revealProgress: 0.4,
            playbackPosition: 12.5,
            wordStart: 12.0,
            allowsMotion: true
        )
        let afterJump = FisheyeSpringEngine.sample(
            normalizedX: 0.3,
            revealProgress: 0.4,
            playbackPosition: 12.5,
            wordStart: 12.0,
            allowsMotion: true
        )
        let settled = FisheyeSpringEngine.sample(
            normalizedX: 0.0,
            revealProgress: 1.0,
            playbackPosition: 13.5,
            wordStart: 12.0,
            allowsMotion: true
        )
        let reduced = FisheyeSpringEngine.sample(
            normalizedX: 0.6,
            revealProgress: 0.2,
            playbackPosition: 12.1,
            wordStart: 12.0,
            allowsMotion: false
        )

        XCTAssertEqual(forward, afterJump)
        XCTAssertGreaterThan(settled.scale, 1.0)
        XCTAssertEqual(settled.blurRadius, 0, accuracy: 0.001)
        XCTAssertEqual(reduced.scale, 1.0, accuracy: 0.001)
        XCTAssertEqual(reduced.depthOffset, 0, accuracy: 0.001)
        XCTAssertEqual(reduced.blurRadius, 0, accuracy: 0.001)
        XCTAssertLessThanOrEqual(forward.blurRadius, FisheyeSpringEngine.maxBlurRadius)
    }

    @MainActor
    func testCoreTextWordTextureCacheEnforcesBoundedLRU() {
        let cache = CoreTextWordTextureCache(maximumEntries: 3)
        XCTAssertEqual(CoreTextWordTextureCache.defaultMaximumEntries, 64)
        XCTAssertEqual(FisheyeMetalWordLayerView.maximumTextures, 64)

        let k1 = WordTextureKey(text: "one", fontName: "System", fontSizePoints: 32)
        let k2 = WordTextureKey(text: "two", fontName: "System", fontSizePoints: 32)
        let k3 = WordTextureKey(text: "three", fontName: "System", fontSizePoints: 32)
        let k4 = WordTextureKey(text: "four", fontName: "System", fontSizePoints: 32)

        _ = cache.image(for: k1)
        _ = cache.image(for: k2)
        _ = cache.image(for: k3)
        XCTAssertEqual(cache.entryCount, 3)

        // Touch k1 so k2 becomes least-recently used
        _ = cache.image(for: k1)
        _ = cache.image(for: k4)
        XCTAssertEqual(cache.entryCount, 3)
        XCTAssertTrue(cache.contains(k1))
        XCTAssertFalse(cache.contains(k2))
        XCTAssertTrue(cache.contains(k3))
        XCTAssertTrue(cache.contains(k4))
    }

    @MainActor
    func testFisheyeVariantsRenderWithAccessibleLineText() {
        for style in [VisualizerThemeKind.styleFisheye, .styleFisheyeVisual] {
            for motion in [true, false] {
                let state = VisualizerFrameState.presentationFixture(position: 0.5, allowsAmbientMotion: motion)
                let renderer = ImageRenderer(
                    content: LyricPresentationView(style: style, state: state).frame(width: 640, height: 360)
                )
                XCTAssertNotNil(renderer.cgImage, "\(style.rawValue) motion=\(motion)")
            }
        }
    }
}
