import XCTest
import Foundation
@testable import Lyromorph

final class UpdateCheckerTests: XCTestCase {
    private final class MockURLProtocol: URLProtocol, @unchecked Sendable {
        nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        override func startLoading() {
            guard let handler = Self.handler else {
                client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
                return
            }
            do {
                let (response, data) = try handler(request)
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: data)
                client?.urlProtocolDidFinishLoading(self)
            } catch {
                client?.urlProtocol(self, didFailWithError: error)
            }
        }

        override func stopLoading() {}
    }

    private func makeSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        MockURLProtocol.handler = handler
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    private static func httpResponse(statusCode: Int, url: URL = UpdateChecker.latestReleaseEndpoint) -> HTTPURLResponse {
        HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
    }

    func testNewerSemanticVersionReturnsUpdateAvailableAndUsesExactEndpoint() async {
        let session = makeSession { request in
            XCTAssertEqual(request.url, UpdateChecker.latestReleaseEndpoint)
            XCTAssertEqual(request.url?.absoluteString, "https://api.github.com/repos/Atrey-Vashishth/Lyromorph/releases/latest")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            XCTAssertLessThanOrEqual(request.timeoutInterval, 15)
            let payload = """
            {"tag_name":"v1.10.0","html_url":"https://github.com/Atrey-Vashishth/Lyromorph/releases/tag/v1.10.0"}
            """
            return (Self.httpResponse(statusCode: 200), Data(payload.utf8))
        }

        let checker = UpdateChecker(currentVersion: "1.2.0", session: session)
        let result = await checker.checkLatestRelease()
        XCTAssertEqual(
            result,
            .updateAvailable(
                current: "1.2.0",
                latest: "1.10.0",
                url: URL(string: "https://github.com/Atrey-Vashishth/Lyromorph/releases/tag/v1.10.0")!
            )
        )
    }

    func testEqualAndOlderVersionsReturnUpToDate() async {
        for (current, remoteTag) in [("1.0.0", "v1.0.0"), ("1.0.0", "1.0.0"), ("1.2.0", "v1.1.9"), ("2.0", "v1.9.9")] {
            let session = makeSession { _ in
                let payload = """
                {"tag_name":"\(remoteTag)","html_url":"https://github.com/Atrey-Vashishth/Lyromorph/releases/tag/\(remoteTag)"}
                """
                return (Self.httpResponse(statusCode: 200), Data(payload.utf8))
            }
            let checker = UpdateChecker(currentVersion: current, session: session)
            let result = await checker.checkLatestRelease()
            XCTAssertEqual(result, .upToDate(current: current), "\(current) vs \(remoteTag)")
        }
    }

    func testMalformedMissingTagOrNonHTTPSReleaseURLReturnsUnavailable() async {
        let payloads = [
            """
            {"html_url":"https://github.com/Atrey-Vashishth/Lyromorph/releases/tag/v2.0.0"}
            """,
            """
            {"tag_name":"not-a-version","html_url":"https://github.com/Atrey-Vashishth/Lyromorph/releases/tag/v2.0.0"}
            """,
            """
            {"tag_name":"v2.0.0"}
            """,
            """
            {"tag_name":"v2.0.0","html_url":"http://github.com/Atrey-Vashishth/Lyromorph/releases/tag/v2.0.0"}
            """,
            """
            {"tag_name":"v2.0.0","html_url":"javascript:alert(1)"}
            """,
            "not json at all"
        ]

        for payload in payloads {
            let session = makeSession { _ in
                (Self.httpResponse(statusCode: 200), Data(payload.utf8))
            }
            let checker = UpdateChecker(currentVersion: "1.0.0", session: session)
            let result = await checker.checkLatestRelease()
            if case .unavailable = result {
                // expected
            } else {
                XCTFail("Expected unavailable for payload \(payload), got \(result)")
            }
        }
    }

    func testNon2xxAndOfflineErrorsReturnUnavailable() async {
        for status in [403, 404, 500] {
            let session = makeSession { _ in
                (Self.httpResponse(statusCode: status), Data("{\"message\":\"error\"}".utf8))
            }
            let checker = UpdateChecker(currentVersion: "1.0.0", session: session)
            let result = await checker.checkLatestRelease()
            if case .unavailable = result {
                // expected
            } else {
                XCTFail("Expected unavailable for HTTP \(status), got \(result)")
            }
        }

        let offlineSession = makeSession { _ in
            throw URLError(.notConnectedToInternet)
        }
        let offlineResult = await UpdateChecker(currentVersion: "1.0.0", session: offlineSession).checkLatestRelease()
        if case .unavailable = offlineResult {
            // expected
        } else {
            XCTFail("Expected unavailable for offline error, got \(offlineResult)")
        }
    }
}
