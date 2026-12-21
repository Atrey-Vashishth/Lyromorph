import XCTest
@testable import LyromorphLyrics
import LyromorphCore

final class LRCLIBProviderTests: XCTestCase {
    func testResponseDecodingUsesSyncedThenPlainLyrics() throws {
        let synced = """
        {"id":1,"trackName":"Song","artistName":"Artist","albumName":"Album","duration":100,"instrumental":false,"plainLyrics":"plain","syncedLyrics":"[00:01.00]hello"}
        """
        let lyrics = try LRCLIBProvider.parseGetResponse(Data(synced.utf8), track: .lyricsFixture)
        XCTAssertEqual(lyrics.quality, .lineInterpolated)
        XCTAssertEqual(lyrics.lines.first?.words.first?.text, "hello")

        let plain = """
        {"id":1,"trackName":"Song","artistName":"Artist","albumName":"Album","duration":100,"instrumental":false,"plainLyrics":"plain","syncedLyrics":null}
        """
        XCTAssertEqual(try LRCLIBProvider.parseGetResponse(Data(plain.utf8), track: .lyricsFixture).quality, .unsynced)
    }

    func testCleanedTitleStripsExplicitRemasterAndFeatTags() {
        XCTAssertEqual(LRCLIBProvider.cleanedTitle("Song (Explicit)"), "Song")
        XCTAssertEqual(LRCLIBProvider.cleanedTitle("Song [Explicit]"), "Song")
        XCTAssertEqual(LRCLIBProvider.cleanedTitle("Crème Brûlée (feat. YoungBoy Never Broke Again)"), "Crème Brûlée")
        XCTAssertEqual(LRCLIBProvider.cleanedTitle("Song (2024 Remastered)"), "Song")
    }

    func testSelectBestSearchResultPrefersSyncedWithinWindow() {
        let unsyncedExact = LRCLIBRecord(duration: 145, instrumental: false, plainLyrics: "plain", syncedLyrics: nil)
        let syncedClose = LRCLIBRecord(duration: 148, instrumental: false, plainLyrics: "plain", syncedLyrics: "[00:01.00]hello")
        let syncedFar = LRCLIBRecord(duration: 210, instrumental: false, plainLyrics: "plain", syncedLyrics: "[00:01.00]far")

        let picked = LRCLIBProvider.selectBestSearchResult(from: [unsyncedExact, syncedFar, syncedClose], duration: 145)
        XCTAssertEqual(picked?.duration, 148)
        XCTAssertTrue(picked?.hasSyncedLyrics == true)

        let farOnly = LRCLIBProvider.selectBestSearchResult(from: [unsyncedExact, syncedFar], duration: 145)
        XCTAssertEqual(farOnly?.duration, 145)
    }

    func testLyricsPrefersSyncedSearchMatchWhenGetReturnsPlainOnly() async throws {
        StubLRCLIBURLProtocol.handler = { request in
            let url = request.url!
            if url.path == "/api/get" {
                let body = """
                {"id":1,"trackName":"Track","artistName":"Artist","albumName":"Album","duration":145,"instrumental":false,"plainLyrics":"plain line","syncedLyrics":null}
                """
                let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                return (resp, Data(body.utf8))
            }
            let body = """
            [
              {"id":2,"trackName":"Track","artistName":"Artist","albumName":"Album","duration":146,"instrumental":false,"plainLyrics":"plain","syncedLyrics":"[00:01.00]Synced line"}
            ]
            """
            let resp = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (resp, Data(body.utf8))
        }
        defer { StubLRCLIBURLProtocol.handler = nil }

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubLRCLIBURLProtocol.self]
        let provider = LRCLIBProvider(session: URLSession(configuration: config))
        let result = try await provider.lyrics(for: .lyricsFixture)
        XCTAssertEqual(result?.quality, .lineInterpolated)
        XCTAssertEqual(result?.lines.first?.text, "Synced line")
    }
}

private final class StubLRCLIBURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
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
