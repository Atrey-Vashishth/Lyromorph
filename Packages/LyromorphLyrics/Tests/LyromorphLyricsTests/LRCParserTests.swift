import XCTest
@testable import LyromorphLyrics
import LyromorphCore

final class LRCParserTests: XCTestCase {
    func testEnhancedLRCProducesDirectWordTiming() {
        let lyrics = LRCParser.parse("[00:01.00]<00:01.00>Hello <00:01.50>wide <00:02.00>world\n[00:03.00]<00:03.00>Again")
        XCTAssertEqual(lyrics.quality, .wordSynced)
        XCTAssertEqual(lyrics.lines[0].words.map(\.text), ["Hello", "wide", "world"])
        XCTAssertEqual(lyrics.lines[0].words[1].start, 1.5, accuracy: 0.000_001)
        XCTAssertEqual(lyrics.lines[0].words[1].end, 2, accuracy: 0.000_001)
        XCTAssertEqual(lyrics.lines[0].words[2].end, 3, accuracy: 0.000_001)
    }

    func testStandardLRCInterpolatesMonotonicallyInsideLongGap() {
        let lyrics = LRCParser.parse("[00:01.00]Hello wide world\n[00:30.00]Next line")
        XCTAssertEqual(lyrics.quality, .lineInterpolated)
        let words = lyrics.lines[0].words
        XCTAssertEqual(words.map(\.text), ["Hello", "wide", "world"])
        XCTAssertEqual(words.first?.start, 1)
        for (previous, current) in zip(words, words.dropFirst()) {
            XCTAssertLessThanOrEqual(previous.start, current.start)
            XCTAssertLessThanOrEqual(previous.end, current.start)
        }
        XCTAssertLessThanOrEqual(words.last!.end, 6)
        XCTAssertEqual(lyrics.lines[0].end, 30)
    }

    func testCommaAndMultiSyllableWeightsAffectDuration() {
        let plain = WordTimingInterpolator.interpolate(text: "bright carpet", start: 0, end: 4)
        XCTAssertGreaterThan(plain[1].end - plain[1].start, plain[0].end - plain[0].start)
        let comma = WordTimingInterpolator.interpolate(text: "wait, now", start: 0, end: 4)
        let noComma = WordTimingInterpolator.interpolate(text: "wait now", start: 0, end: 4)
        XCTAssertGreaterThan(comma[0].end - comma[0].start, noComma[0].end - noComma[0].start)
    }

    func testPlainLyricsAndInstrumentalAreMarked() {
        let plain = LRCParser.parse("Just some words\nwithout timing")
        XCTAssertEqual(plain.quality, .unsynced)
        XCTAssertEqual(plain.lines.count, 2)
        let instrumental = LRCParser.parse("[Instrumental]")
        XCTAssertEqual(instrumental.quality, .instrumental)
        XCTAssertTrue(instrumental.lines.isEmpty)
    }

    func testMalformedTimingDoesNotCrashOrProduceInvalidWords() {
        let parsed = LRCParser.parse("[xx:broken]Hello\n[00:99.99]Still valid seconds")
        for line in parsed.lines {
            XCTAssertTrue(line.isValid)
            for word in line.words { XCTAssertTrue(word.isValid) }
        }
    }

    func testLRCLIBTitleCleaning() {
        XCTAssertEqual(
            LRCLIBProvider.cleanedTitle("Song Title (Remastered 2011) feat. Other Artist"),
            "Song Title"
        )
    }
}
