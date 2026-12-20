import XCTest
import Foundation
@testable import Lyromorph

final class LicenseResourceTests: XCTestCase {
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    func testBundledLicenseExactlyMatchesRootLicense() throws {
        let rootLicenseURL = repoRoot.appending(path: "LICENSE")
        let appResourceURL = repoRoot.appending(path: "App/Resources/LICENSE.txt")

        let rootText = try String(contentsOf: rootLicenseURL, encoding: .utf8)
        let resourceText = try String(contentsOf: appResourceURL, encoding: .utf8)
        XCTAssertEqual(resourceText, rootText)

        let bundledText = try XCTUnwrap(LicenseResource.bundledText())
        XCTAssertEqual(bundledText, rootText)
    }

    func testPrivacyPolicyDocumentsOnDemandUpdateChecks() throws {
        let privacyURL = repoRoot.appending(path: "PRIVACY.md")
        let privacyText = try String(contentsOf: privacyURL, encoding: .utf8)

        XCTAssertTrue(privacyText.contains("api.github.com/repos/Atrey-Vashishth/Lyromorph/releases/latest"))
        XCTAssertTrue(privacyText.localizedCaseInsensitiveContains("on demand") || privacyText.localizedCaseInsensitiveContains("on-demand"))
        XCTAssertTrue(privacyText.localizedCaseInsensitiveContains("no background"))
        XCTAssertTrue(privacyText.localizedCaseInsensitiveContains("IP"))
    }
}
