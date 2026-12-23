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

    func testMapMountBudgetStaysBoundedUnderStress() {
        let selected = MapMountBudget.liveMapIDs(for: (0..<1_000).map(String.init))
        XCTAssertEqual(selected, Set(["998", "999"]))
    }

    func testRenderInvalidationSkipsRepeatedIdenticalInputs() {
        var invalidation = RenderInvalidation<String>()
        var invalidationCount = 0
        for _ in 0..<10_000 {
            if invalidation.needsDisplay(for: "same") { invalidationCount += 1 }
        }
        XCTAssertEqual(invalidationCount, 1)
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
            "Play something in Apple Music or Spotify"
        )
    }

    func testPlaybackTimeFormattingHandlesEdges() {
        XCTAssertEqual(formatPlaybackTime(0), "0:00")
        XCTAssertEqual(formatPlaybackTime(9), "0:09")
        XCTAssertEqual(formatPlaybackTime(65), "1:05")
        XCTAssertEqual(formatPlaybackTime(3_600), "60:00")
        XCTAssertEqual(formatPlaybackTime(-10), "0:00")
        XCTAssertEqual(formatPlaybackTime(.infinity), "0:00")
        XCTAssertEqual(formatPlaybackTime(.nan), "0:00")
    }

    func testScrubbingSeeksOnlyAfterEditingEnds() {
        var scrubbing = PlaybackScrubbing()
        XCTAssertNil(scrubbing.finish())
        scrubbing.update(42.5)
        XCTAssertEqual(scrubbing.finish(), 42.5)
        XCTAssertNil(scrubbing.finish())
    }

    func testCompleteScrubbingSeeksOnceAndResetClearsPosition() {
        var scrubbing = PlaybackScrubbing()
        scrubbing.update(12)
        var seeks: [TimeInterval] = []
        completeScrubbing(&scrubbing) { seeks.append($0) }
        XCTAssertEqual(seeks, [12])
        completeScrubbing(&scrubbing) { seeks.append($0) }
        XCTAssertEqual(seeks.count, 1)
        scrubbing.update(33)
        scrubbing.reset()
        XCTAssertNil(scrubbing.position)
    }

    func testPlaybackTimeFormattingRejectsOutOfRangeFiniteValues() {
        XCTAssertEqual(formatPlaybackTime(.greatestFiniteMagnitude), "0:00")
        XCTAssertEqual(formatPlaybackTime(-.greatestFiniteMagnitude), "0:00")
    }

    func testShaderUniformLayoutIsStable() {
        XCTAssertEqual(MemoryLayout<EdgeGlowUniforms>.stride, 128)
        var uniforms = EdgeGlowUniforms()
        XCTAssertEqual(uniforms.colorCount, 4)
        XCTAssertEqual(uniforms.speed, 1, accuracy: 0.0001)
        XCTAssertEqual(uniforms.safeAreaTop, 0, accuracy: 0.0001)
        XCTAssertEqual(uniforms.topExclusionWidth, 0, accuracy: 0.0001)
        uniforms.animationStyle = 2
        uniforms.safeAreaTop = 64
        uniforms.topExclusionWidth = 400
        XCTAssertEqual(uniforms.animationStyle, 2)
        XCTAssertEqual(uniforms.safeAreaTop, 64, accuracy: 0.0001)
        XCTAssertEqual(uniforms.topExclusionWidth, 400, accuracy: 0.0001)
    }
}
