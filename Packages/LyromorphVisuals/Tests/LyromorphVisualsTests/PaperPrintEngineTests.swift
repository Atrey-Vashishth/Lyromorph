import XCTest
@testable import LyromorphVisuals

final class PaperPrintEngineTests: XCTestCase {
    func testPrintLayoutHelpersMatchSpecifiedValues() {
        XCTAssertEqual(PaperPrintEngine.typesetPage(progress: -0.1, pageCount: 4), 0)
        XCTAssertEqual(PaperPrintEngine.typesetPage(progress: 0.5, pageCount: 4), 2)
        XCTAssertEqual(PaperPrintEngine.typesetPage(progress: 1.1, pageCount: 4), 3)
        XCTAssertEqual(PaperPrintEngine.highlightWidth(progress: 0.5, textWidth: 300), 150)
        XCTAssertEqual(PaperPrintEngine.paperSeed(trackID: "track", lineIndex: 2), PaperPrintEngine.paperSeed(trackID: "track", lineIndex: 2))
        XCTAssertNotEqual(PaperPrintEngine.paperSeed(trackID: "track", lineIndex: 2), PaperPrintEngine.paperSeed(trackID: "other", lineIndex: 2))
    }

    func testInvalidInputsStayBoundedAndFinite() {
        XCTAssertEqual(PaperPrintEngine.typesetPage(progress: 0.5, pageCount: 0), 0)
        XCTAssertEqual(PaperPrintEngine.typesetPage(progress: 0.5, pageCount: -1), 0)
        XCTAssertEqual(PaperPrintEngine.typesetPage(progress: .nan, pageCount: 4), 0)
        XCTAssertEqual(PaperPrintEngine.highlightWidth(progress: 1, textWidth: -10), 0)
        XCTAssertEqual(PaperPrintEngine.highlightWidth(progress: 1, textWidth: .nan), 0)
        XCTAssertEqual(PaperPrintEngine.highlightWidth(progress: -1, textWidth: 300), 0)
        XCTAssertEqual(PaperPrintEngine.highlightWidth(progress: 2, textWidth: 300), 300)
        XCTAssertNotEqual(PaperPrintEngine.paperSeed(trackID: "track", lineIndex: 2), PaperPrintEngine.paperSeed(trackID: "track", lineIndex: 3))
    }
}
