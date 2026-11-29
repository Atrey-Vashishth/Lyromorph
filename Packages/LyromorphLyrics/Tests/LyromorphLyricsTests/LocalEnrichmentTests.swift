import XCTest
@testable import LyromorphLyrics
import LyromorphCore

final class LocalEnrichmentTests: XCTestCase {
    func testEmojiCuesAreMatchedAndCappedAtTwoPerLine() async throws {
        let line = TimedLine(words: [
            TimedWord(text: "car", start: 0, end: 1),
            TimedWord(text: "fire", start: 1, end: 2),
            TimedWord(text: "rain", start: 2, end: 3)
        ])
        let lyrics = TimedTrackLyrics(lines: [line], quality: .lineInterpolated, providerID: "test")
        let result = try await LocalRuleEnrichmentProvider().enrich(track: .lyricsFixture, lyrics: lyrics)
        let emojis = result.cues.filter { $0.lineIndex == 0 && $0.emoji != nil }
        XCTAssertEqual(emojis.count, 2)
        XCTAssertEqual(emojis.map(\.emoji), ["🚗", "🔥"])
        XCTAssertEqual(emojis.map(\.wordIndex), [0, 1])
    }

    func testLandmarkUsesRealShibuyaCoordinates() async throws {
        let line = TimedLine(words: [TimedWord(text: "Tokyo", start: 0, end: 1)])
        let lyrics = TimedTrackLyrics(lines: [line], quality: .wordSynced, providerID: "test")
        let result = try await LocalRuleEnrichmentProvider().enrich(track: .lyricsFixture, lyrics: lyrics)
        let landmark = result.cues.compactMap(\.landmark).first
        XCTAssertEqual(landmark?.name, "Shibuya Crossing")
        XCTAssertEqual(landmark?.coordinate.latitude ?? 0, 35.6595, accuracy: 0.0001)
        XCTAssertEqual(landmark?.coordinate.longitude ?? 0, 139.7005, accuracy: 0.0001)
    }

    func testInstrumentalReceivesSettingLandmark() async throws {
        let lyrics = TimedTrackLyrics(lines: [], quality: .instrumental, providerID: "test")
        let result = try await LocalRuleEnrichmentProvider().enrich(track: .lyricsFixture, lyrics: lyrics)
        XCTAssertFalse(result.cues.isEmpty)
        XCTAssertNotNil(result.cues.first?.landmark)
    }
}
