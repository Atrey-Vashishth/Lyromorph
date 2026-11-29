import XCTest
@testable import LyromorphVisuals
import LyromorphCore

final class VisualPipelineTests: XCTestCase {
    func testLyricsTimelineFindsActiveWordAndUpcomingLine() {
        let lyrics = TimedTrackLyrics(lines: [
            TimedLine(words: [
                TimedWord(text: "hello", start: 1, end: 2),
                TimedWord(text: "world", start: 2, end: 3)
            ], start: 1, end: 3),
            TimedLine(words: [TimedWord(text: "again", start: 5, end: 6)], start: 5, end: 6)
        ], quality: .wordSynced, providerID: "test")
        XCTAssertEqual(LyricsTimeline.activeLine(in: lyrics, at: 2.2), 0)
        let active = LyricsTimeline.activeWord(in: lyrics, at: 2.2)
        XCTAssertEqual(active?.line, 0)
        XCTAssertEqual(active?.word, 1)
        XCTAssertEqual(LyricsTimeline.upcomingLine(in: lyrics, at: 4.2), 1)
        XCTAssertNil(LyricsTimeline.activeLine(in: lyrics, at: 4.2))
    }

    func testMapMountBudgetRetainsOnlyTwoNewestCards() {
        var budget = MapMountBudget()
        budget.mount("one")
        budget.mount("two")
        budget.mount("three")
        XCTAssertEqual(budget.visibleIDs, ["two", "three"])
        XCTAssertEqual(MapMountBudget.maximumLiveMaps, 2)
    }

    func testStaticRenderInvalidationSkipsIdenticalInputs() {
        var invalidation = RenderInvalidation<String>()
        XCTAssertTrue(invalidation.needsDisplay(for: "palette-a"))
        XCTAssertFalse(invalidation.needsDisplay(for: "palette-a"))
        XCTAssertTrue(invalidation.needsDisplay(for: "palette-b"))
        XCTAssertFalse(invalidation.needsDisplay(for: "palette-b"))
    }

    func testEmptyStateDoesNotAskForMusicWhenTrackIsActive() {
        XCTAssertEqual(
            VisualEmptyStateCopy.message(quality: nil, hasTrack: true),
            "Waiting for lyrics…"
        )
        XCTAssertEqual(
            VisualEmptyStateCopy.message(quality: nil, hasTrack: false),
            "Play something in Apple Music"
        )
    }

    func testShaderUniformLayoutIsStable() {
        XCTAssertEqual(MemoryLayout<EdgeGlowUniforms>.stride, 112)
        var uniforms = EdgeGlowUniforms()
        XCTAssertEqual(uniforms.colorCount, 4)
        uniforms.animationStyle = 2
        XCTAssertEqual(uniforms.animationStyle, 2)
    }
}
