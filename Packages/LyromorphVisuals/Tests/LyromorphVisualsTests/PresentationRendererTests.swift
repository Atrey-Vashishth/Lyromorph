import XCTest
@testable import LyromorphVisuals

@MainActor
final class PresentationRendererTests: XCTestCase {
    func testCentralRendererHandlesEveryPresentationRoute() throws {
        let frame = try XCTUnwrap(PresentationFrame(state: .presentationFixture(position: 0.5)))
        for route in PresentationRoute.allCases {
            _ = PresentationRenderer.view(for: route, frame: frame)
        }
    }
}
