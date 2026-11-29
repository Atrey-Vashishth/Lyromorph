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
}
