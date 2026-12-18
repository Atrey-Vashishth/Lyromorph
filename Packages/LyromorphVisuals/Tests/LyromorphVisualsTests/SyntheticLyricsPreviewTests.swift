import XCTest
@testable import LyromorphVisuals
import LyromorphCore

final class SyntheticLyricsPreviewTests: XCTestCase {
    func testFixtureContainsOriginalSyntheticTextAndNoArtwork() throws {
        let state = SyntheticLyricsPreview.frameState(
            at: 0,
            viewport: ViewportSize(width: 900, height: 650),
            typography: TypographySettings()
        )
        let lyrics = try XCTUnwrap(state.lyrics)
        let track = try XCTUnwrap(state.playback.track)

        XCTAssertEqual(lyrics.lines.map(\.text), [
            "Paper lanterns drift above",
            "Silver ripples count the rain",
            "A patient sparrow folds the dawn",
            "We trade our names for rain"
        ])
        XCTAssertEqual(lyrics.quality, .wordSynced)
        XCTAssertEqual(lyrics.providerID, "synthetic-preview")
        XCTAssertEqual(track.persistentID, "synthetic-lyrics-preview")
        XCTAssertEqual(track.duration, 24)
        XCTAssertNil(track.artworkData)
        XCTAssertNil(state.enrichment)
        XCTAssertEqual(state.audio, .zero)
        XCTAssertFalse(state.edgeGlow.isEnabled)
        XCTAssertFalse(state.showsClock)
    }

    func testNegativeAndNonFinitePositionsClampToZero() throws {
        let expected = SyntheticLyricsPreview.frameState(
            at: 0,
            viewport: ViewportSize(width: 640, height: 360),
            typography: TypographySettings()
        )

        for position in [-1, -Double.infinity, Double.nan, Double.infinity] {
            let actual = SyntheticLyricsPreview.frameState(
                at: position,
                viewport: ViewportSize(width: 640, height: 360),
                typography: TypographySettings()
            )
            XCTAssertEqual(actual.playback.position, 0)
            XCTAssertEqual(actual.playback.sampledAt, 0)
            XCTAssertEqual(actual.playback.track, expected.playback.track)
            XCTAssertEqual(actual.lyrics, expected.lyrics)
        }
    }

    func testOnlyLocalPreviewPositionWrapsAtDuration() throws {
        let viewport = ViewportSize(width: 800, height: 500)
        let expected = SyntheticLyricsPreview.frameState(
            at: 1.25,
            viewport: viewport,
            typography: TypographySettings()
        )
        let wrapped = SyntheticLyricsPreview.frameState(
            at: SyntheticLyricsPreview.duration + 1.25,
            viewport: viewport,
            typography: TypographySettings()
        )
        let atDuration = SyntheticLyricsPreview.frameState(
            at: SyntheticLyricsPreview.duration,
            viewport: viewport,
            typography: TypographySettings()
        )

        XCTAssertEqual(SyntheticLyricsPreview.duration, 24)
        XCTAssertEqual(wrapped.playback.position, 1.25, accuracy: 0.000_001)
        XCTAssertEqual(wrapped.playback.track, expected.playback.track)
        XCTAssertEqual(wrapped.lyrics, expected.lyrics)
        XCTAssertEqual(wrapped.viewport, expected.viewport)
        XCTAssertEqual(atDuration.playback.position, 0)
        XCTAssertEqual(atDuration.playback.duration, 24)
        XCTAssertEqual(atDuration.lyrics, expected.lyrics)
    }

    func testIdenticalInputProducesIdenticalPresentationAndIdentity() throws {
        let viewport = ViewportSize(width: 1_200, height: 750)
        let typography = TypographySettings(font: .newYork, textScale: 1.2)
        let first = SyntheticLyricsPreview.frameState(at: 7.25, viewport: viewport, typography: typography)
        let second = SyntheticLyricsPreview.frameState(at: 7.25, viewport: viewport, typography: typography)

        XCTAssertEqual(first.playback, second.playback)
        XCTAssertEqual(first.lyrics, second.lyrics)
        XCTAssertEqual(first.palette, second.palette)
        XCTAssertEqual(first.viewport, second.viewport)
        XCTAssertEqual(PresentationFrame(state: first), PresentationFrame(state: second))
        XCTAssertEqual(first.playback.track?.persistentID, "synthetic-lyrics-preview")
    }
}
