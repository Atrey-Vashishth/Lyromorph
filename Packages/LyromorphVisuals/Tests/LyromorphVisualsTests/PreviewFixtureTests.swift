import XCTest
@testable import LyromorphVisuals

final class PreviewFixtureTests: XCTestCase {
    func testMockPlayerExercisesFastAndInstrumentalStates() {
        let player = MockVisualizerPlayer(state: .previewFastVocals)
        XCTAssertNotNil(player.state.lyrics)
        player.useInstrumental()
        XCTAssertEqual(player.state.lyrics?.quality, .instrumental)
        XCTAssertTrue(player.state.lyrics?.lines.isEmpty == true)
    }
}
