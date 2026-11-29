import XCTest
@testable import LyromorphVisuals
import LyromorphCore

final class ConstellationLayoutTests: XCTestCase {
    func testLayoutIsDeterministicAndLabelsNeverOverlap() {
        let words = ["Night", "drive", "through", "the", "electric", "city", "with", "you"].enumerated().map {
            TimedWord(text: $0.element, start: Double($0.offset), end: Double($0.offset + 1))
        }
        let viewport = ViewportSize(width: 1_440, height: 900)
        let first = ConstellationLayout.layout(phraseID: "phrase-1", words: words, viewport: viewport, showsClock: true, edgeThickness: 0.35)
        let second = ConstellationLayout.layout(phraseID: "phrase-1", words: words, viewport: viewport, showsClock: true, edgeThickness: 0.35)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first.count, words.count)
        for (index, node) in first.enumerated() {
            XCTAssertTrue(node.safeBounds.contains(node.labelCenter))
            for other in first.dropFirst(index + 1) {
                XCTAssertFalse(node.labelRect.insetBy(dx: -4, dy: -4).intersects(other.labelRect))
            }
        }
    }

    func testLayoutRespectsReservedClockZone() {
        let words = (0..<5).map { TimedWord(text: "word\($0)", start: Double($0), end: Double($0) + 1) }
        let nodes = ConstellationLayout.layout(
            phraseID: "clock",
            words: words,
            viewport: ViewportSize(width: 1_280, height: 800),
            showsClock: true,
            edgeThickness: 0.5
        )
        XCTAssertTrue(nodes.allSatisfy { $0.labelRect.minY >= 140 })
    }
}
