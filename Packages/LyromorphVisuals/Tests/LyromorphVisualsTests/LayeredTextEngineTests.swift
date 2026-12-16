import XCTest
@testable import LyromorphVisuals

final class LayeredTextEngineTests: XCTestCase {
    func testLayerAndHistoryHelpersStayBounded() {
        XCTAssertEqual(LayeredTextEngine.echoLayers(wordCount: 100), 6)
        XCTAssertEqual(LayeredTextEngine.prismLayers(wordCount: 100), 3)
        XCTAssertEqual(LayeredTextEngine.hingeAngle(progress: -1), -65)
        XCTAssertEqual(LayeredTextEngine.hingeAngle(progress: 2), 65)
        XCTAssertEqual(LayeredTextEngine.torqueSceneIndex(progress: 0.49), 0)
        XCTAssertEqual(LayeredTextEngine.torqueSceneIndex(progress: 0.5), 1)
        XCTAssertEqual(LayeredTextEngine.rushHistory(active: 10), [7, 8, 9, 10])
        XCTAssertEqual(LayeredTextEngine.rushHistory(active: 1), [0, 1])
    }

    func testEmptyAndInvalidInputsStayFinite() {
        XCTAssertEqual(LayeredTextEngine.echoLayers(wordCount: 0), 0)
        XCTAssertEqual(LayeredTextEngine.echoLayers(wordCount: -1), 0)
        XCTAssertEqual(LayeredTextEngine.prismLayers(wordCount: 0), 0)
        XCTAssertEqual(LayeredTextEngine.prismLayers(wordCount: -1), 0)
        XCTAssertEqual(LayeredTextEngine.hingeAngle(progress: .nan), -65)
        XCTAssertEqual(LayeredTextEngine.hingeAngle(progress: .infinity), -65)
        XCTAssertEqual(LayeredTextEngine.torqueSceneIndex(progress: .nan), 0)
        XCTAssertEqual(LayeredTextEngine.rushHistory(active: 0), [0])
        XCTAssertEqual(LayeredTextEngine.rushHistory(active: -1), [])
    }
}
