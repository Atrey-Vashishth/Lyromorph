import XCTest
@testable import LyromorphLyrics
import LyromorphCore

final class HybridProviderTests: XCTestCase {
    func testTTMLParserMapsSpanTimesToWords() throws {
        let ttml = """
        <tt xmlns="http://www.w3.org/ns/ttml"><body><div>
        <p begin="1.0s" end="4.0s"><span begin="1.0s" end="1.4s">Hello</span> <span begin="1.5s" end="2.0s">world</span></p>
        </div></body></tt>
        """
        let lyrics = try TTMLParser.parse(ttml)
        XCTAssertEqual(lyrics.quality, .wordSynced)
        XCTAssertEqual(lyrics.lines[0].words.map(\.text), ["Hello", "world"])
        XCTAssertEqual(lyrics.lines[0].words[1].start, 1.5, accuracy: 0.000_001)
        XCTAssertEqual(lyrics.lines[0].end, 4, accuracy: 0.000_001)
    }

    func testLLMResponseValidationAcceptsRealCue() throws {
        let json = """
        {"choices":[{"message":{"content":"{\\\"cues\\\":[{\\\"lineIndex\\\":0,\\\"wordIndex\\\":0,\\\"emoji\\\":\\\"🚗\\\",\\\"landmark\\\":{\\\"name\\\":\\\"Apple Park\\\",\\\"latitude\\\":37.3346,\\\"longitude\\\":-122.0090}}]}"}}]}
        """
        let cues = try LLMEnrichmentProvider.parseResponse(Data(json.utf8), lyrics: .lyricsFixture)
        XCTAssertEqual(cues.count, 1)
        XCTAssertEqual(cues[0].emoji, "🚗")
        XCTAssertEqual(cues[0].landmark?.name, "Apple Park")
    }

    func testLLMResponseRejectsInvalidCoordinates() {
        let json = """
        {"choices":[{"message":{"content":"{\\\"cues\\\":[{\\\"lineIndex\\\":0,\\\"landmark\\\":{\\\"name\\\":\\\"Nowhere\\\",\\\"latitude\\\":999,\\\"longitude\\\":0}}]}"}}]}
        """
        XCTAssertThrowsError(try LLMEnrichmentProvider.parseResponse(Data(json.utf8), lyrics: .lyricsFixture))
    }

    func testEndpointAllowsHTTPSAndLoopbackOnly() throws {
        XCTAssertEqual(try LLMEnrichmentProvider.validatedEndpoint("https://api.openai.com").host, "api.openai.com")
        XCTAssertEqual(try LLMEnrichmentProvider.validatedEndpoint("http://localhost:11434").host, "localhost")
        XCTAssertThrowsError(try LLMEnrichmentProvider.validatedEndpoint("http://example.com"))
        XCTAssertThrowsError(try LLMEnrichmentProvider.validatedEndpoint("https://user:secret@example.com"))
    }

    func testInMemorySecretsRoundTrip() async {
        let store = InMemorySecretsStore()
        await store.set("token", for: .mediaUserToken)
        let value = await store.string(for: .mediaUserToken)
        XCTAssertEqual(value, "token")
        await store.remove(.mediaUserToken)
        let removed = await store.string(for: .mediaUserToken)
        XCTAssertNil(removed)
    }
}
