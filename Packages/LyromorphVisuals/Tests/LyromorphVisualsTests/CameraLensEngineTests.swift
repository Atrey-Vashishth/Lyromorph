import XCTest
@testable import LyromorphVisuals
import LyromorphCore

final class CameraLensEngineTests: XCTestCase {
    func testProjectionHelpersStayBounded() {
        let offset = CameraLensEngine.fisheyeOffset(normalizedX: 1, normalizedY: 1, viewport: ViewportSize(width: 800, height: 400))
        XCTAssertLessThanOrEqual(hypot(offset.x, offset.y), 0.65 * 400)
        XCTAssertEqual(CameraLensEngine.focusScale(progress: 0), 0.8)
        XCTAssertEqual(CameraLensEngine.focusScale(progress: 1), 1)
        XCTAssertEqual(CameraLensEngine.orbitPoint(angle: 0, radius: 100, viewport: ViewportSize(width: 0, height: 0)).x, 100)
        XCTAssertEqual(CameraLensEngine.orbitPoint(angle: .pi, radius: 100, viewport: ViewportSize(width: 0, height: 0)).x, -100)
        XCTAssertLessThanOrEqual(CameraLensEngine.starCount(viewport: ViewportSize(width: 8_000, height: 4_000)), 64)
    }

    func testLensPhaseIsPlaybackDrivenBoundedAndFrozenWithoutMotion() {
        XCTAssertEqual(CameraLensEngine.lensPhase(position: 0, allowsMotion: true), 0)
        XCTAssertEqual(CameraLensEngine.lensPhase(position: 3, allowsMotion: true), 0.25, accuracy: 0.001)
        XCTAssertEqual(CameraLensEngine.lensPhase(position: 15, allowsMotion: true), 0.25, accuracy: 0.001)
        XCTAssertEqual(CameraLensEngine.lensPhase(position: 3, allowsMotion: false), 0)
        XCTAssertEqual(CameraLensEngine.lensPhase(position: .nan, allowsMotion: true), 0)
    }

    func testFisheyeAccentsUseStableBoundedOriginalSeeds() {
        for originalIndex in 0..<100 {
            let seed = "track:0:\(originalIndex)"
            let accent = CameraLensEngine.accentIndex(seed: seed, symbolCount: 4)
            XCTAssertEqual(accent, CameraLensEngine.accentIndex(seed: seed, symbolCount: 4))
            XCTAssertTrue((0..<4).contains(accent))
        }
        XCTAssertEqual(CameraLensEngine.accentIndex(seed: "track", symbolCount: 0), 0)
    }

    func testLyricOrbitIsDeterministicBoundedAndReducedMotionSafe() {
        let viewport = ViewportSize(width: 640, height: 360)
        let early = CameraLensEngine.lyricOrbitOffset(
            position: 1,
            seed: "track:0:6",
            allowsMotion: true,
            viewport: viewport
        )
        let repeated = CameraLensEngine.lyricOrbitOffset(
            position: 1,
            seed: "track:0:6",
            allowsMotion: true,
            viewport: viewport
        )
        let later = CameraLensEngine.lyricOrbitOffset(
            position: 2,
            seed: "track:0:6",
            allowsMotion: true,
            viewport: viewport
        )

        XCTAssertEqual(early, repeated)
        XCTAssertNotEqual(early, later)
        XCTAssertLessThanOrEqual(hypot(early.x, early.y), 18.001)
        XCTAssertEqual(CameraLensEngine.lyricOrbitOffset(
            position: 1,
            seed: "track:0:6",
            allowsMotion: false,
            viewport: viewport
        ), .zero)
        XCTAssertEqual(CameraLensEngine.lyricOrbitOffset(
            position: .nan,
            seed: "track:0:6",
            allowsMotion: true,
            viewport: viewport
        ), .zero)
    }
}
