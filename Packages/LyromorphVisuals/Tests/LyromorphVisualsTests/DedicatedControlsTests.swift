import XCTest
@testable import LyromorphVisuals
import LyromorphCore

@MainActor
final class DedicatedControlsTests: XCTestCase {
    func testEveryNonMinimalThemeUsesSharedDedicatedControls() {
        for theme in VisualizerThemeKind.allCases where theme != .minimalCanvas {
            XCTAssertTrue(DedicatedControlsPolicy.usesSharedOverlay(for: theme), theme.rawValue)
        }
        XCTAssertFalse(DedicatedControlsPolicy.usesSharedOverlay(for: .minimalCanvas))
    }

    func testDisplayModeMenuCoversEveryMode() {
        XCTAssertEqual(DisplayMode.allCases.map(DisplayModeMenu.title(for:)), ["Single", "Mirror", "Split"])
    }
}
