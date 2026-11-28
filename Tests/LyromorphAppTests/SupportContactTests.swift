import XCTest
@testable import Lyromorph

final class SupportContactTests: XCTestCase {
    func testBugReportURLUsesMaintainerEmail() {
        XCTAssertEqual(
            SupportContact.bugReportURL.absoluteString,
            "mailto:atrey.work@gmail.com?subject=Lyromorph%20Bug%20Report"
        )
    }
}
