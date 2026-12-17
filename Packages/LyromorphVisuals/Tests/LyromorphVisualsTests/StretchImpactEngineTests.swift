import XCTest
@testable import LyromorphVisuals

final class StretchImpactEngineTests: XCTestCase {
    func testTransformHelpersStayBounded() {
        XCTAssertEqual(StretchImpactEngine.elasticScale(progress: 0), 1)
        XCTAssertEqual(StretchImpactEngine.elasticScale(progress: 0.45), 1.35, accuracy: 0.001)
        XCTAssertEqual(StretchImpactEngine.elasticScale(progress: 1), 1)
        XCTAssertEqual(StretchImpactEngine.stompAngle(progress: 0.5), -24)
        XCTAssertEqual(StretchImpactEngine.warpScale(progress: 1), 2)
        XCTAssertEqual(StretchImpactEngine.recoilOffset(progress: 0, width: 400), 400)
        XCTAssertEqual(StretchImpactEngine.recoilOffset(progress: 1, width: 400), 0)
        XCTAssertEqual(StretchImpactEngine.flexLineIndices(active: 5, lineCount: 8), [4, 5, 6])
        XCTAssertEqual(StretchImpactEngine.flexLineIndices(active: 0, lineCount: 1), [0])
    }

    func testStompBoundsOnlyHistoryBeforeTheActiveWord() {
        let preceding = String(repeating: "h", count: 120)
        let text = StretchImpactEngine.stompText([preceding, "ACTIVE"], maximumHistory: 96)

        XCTAssertTrue(text.hasSuffix("ACTIVE"))
        XCTAssertEqual(text.count, 102)

        let longActiveWord = String(repeating: "A", count: 120)
        let longActiveText = StretchImpactEngine.stompText(["before", longActiveWord], maximumHistory: 96)
        XCTAssertTrue(longActiveText.hasSuffix(longActiveWord))
        XCTAssertEqual(longActiveText.count, 127)
    }

    func testStompContentBoundsHistoryViewsAndPreservesActiveWord() {
        let activeWord = String(repeating: "A", count: 120)
        let content = StretchImpactEngine.stompContent([
            String(repeating: "h", count: 120),
            activeWord
        ])

        XCTAssertEqual(content.history.count, 96)
        XCTAssertEqual(content.activeWord, activeWord)
        XCTAssertLessThanOrEqual(content.history.count + 1, 97)
    }
}
