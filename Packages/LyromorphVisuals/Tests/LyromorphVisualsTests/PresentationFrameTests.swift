import XCTest
@testable import LyromorphVisuals
import LyromorphCore

final class PresentationFrameTests: XCTestCase {
    func testFrameRevealsTimedWordsAndExposesShip() throws {
        let frame = try XCTUnwrap(PresentationFrame(state: .presentationFixture(position: 0.5)))
        XCTAssertEqual(frame.trackID, "fixture-track")
        XCTAssertEqual(frame.lineIndex, 0)
        XCTAssertEqual(frame.lineText, "one two")
        XCTAssertEqual(frame.words.map(\.text), ["one"])
        XCTAssertEqual(frame.words[0].revealProgress, 0.5, accuracy: 0.001)
        XCTAssertEqual(frame.quality, .wordSynced)
        XCTAssertEqual(PresentationPrimitives.progress(position: 1, start: 1, end: 1), 1)
        XCTAssertEqual(PresentationPrimitives.progress(position: 0, start: 1, end: 1), 0)
        XCTAssertTrue(PresentationCatalog.availableSections.flatMap(\.themes).contains(.styleShip))
    }

    func testFrameUsesCurrentTrackIdentity() throws {
        var state = VisualizerFrameState.presentationFixture(position: 0.5)
        state.playback.track?.persistentID = "another-track"

        let frame = try XCTUnwrap(PresentationFrame(state: state))

        XCTAssertEqual(frame.trackID, "another-track")
    }

    func testEmptyAndInstrumentalLyricsDoNotCreateFrames() {
        var missing = VisualizerFrameState.presentationFixture(position: 0.5)
        missing.lyrics = nil
        XCTAssertNil(PresentationFrame(state: missing))

        var empty = VisualizerFrameState.presentationFixture(position: 0.5)
        empty.lyrics?.lines = []
        XCTAssertNil(PresentationFrame(state: empty))

        var instrumental = VisualizerFrameState.presentationFixture(position: 0.5)
        instrumental.lyrics?.quality = .instrumental
        XCTAssertNil(PresentationFrame(state: instrumental))
    }

    func testFirstWordAppearsImmediatelyAtLineStart() throws {
        let frame = try XCTUnwrap(PresentationFrame(state: .presentationFixture(position: 0.0)))
        XCTAssertEqual(frame.words.map(\.text), ["one"])
        XCTAssertEqual(frame.words[0].revealProgress, 0.0, accuracy: 0.001)
    }
}
