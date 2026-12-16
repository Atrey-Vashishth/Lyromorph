import XCTest
@testable import LyromorphVisuals

final class WordLayoutEngineTests: XCTestCase {
    func testLayoutHelpersStayDeterministicAndBounded() {
        XCTAssertEqual(WordLayoutEngine.slantVisibleCharacters("abcd", progress: 0.5), "ab")
        XCTAssertEqual(WordLayoutEngine.reelWords(count: 30, maximum: 12), Array(18..<30))
        let offsets = WordLayoutEngine.scatterOffsets(count: 24, seed: "track-line")
        XCTAssertEqual(offsets.count, 24)
        XCTAssertEqual(offsets, WordLayoutEngine.scatterOffsets(count: 24, seed: "track-line"))
        XCTAssertTrue(offsets.allSatisfy { abs($0.x) <= 80 && abs($0.y) <= 60 })
        XCTAssertEqual(WordLayoutEngine.mosaicColumns(viewportWidth: 600, wordCount: 4), 2)
        XCTAssertEqual(WordLayoutEngine.mosaicColumns(viewportWidth: 0, wordCount: 4), 1)
    }

    func testVisibleWordsKeepOnlyNewestTwentyFour() {
        XCTAssertEqual(WordLayoutEngine.visibleWords(count: 30), Array(6..<30))
        XCTAssertEqual(WordLayoutEngine.visibleWords(count: 4), Array(0..<4))
    }

    func testScatterOffsetsUseOriginalWordIndicesAfterCapping() {
        let early = WordLayoutEngine.scatterOffsets(indices: Array(0..<25), seed: "track-line")
        let late = WordLayoutEngine.scatterOffsets(indices: Array(6..<30), seed: "track-line")

        XCTAssertEqual(early[6], late[0])
        XCTAssertEqual(early[24], late[18])
    }
}
