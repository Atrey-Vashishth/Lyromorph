import XCTest
@testable import LyromorphVisuals

@MainActor
final class FisheyeVisualTests: XCTestCase {
    func testIconStackUsesConservativeTransformedHeightAllowance() {
        XCTAssertEqual(FisheyeVisualView.contentVerticalScale, 2.0)
    }
}
