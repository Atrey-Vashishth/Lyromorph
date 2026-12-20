import XCTest
@testable import LyromorphLyrics
import LyromorphCore

final class ContextualLocationResolverTests: XCTestCase {
    private actor CountingSearcher {
        var queries: [String] = []
        var result: LandmarkCue? = LandmarkCue(
            name: "Kyoto",
            coordinate: LandmarkCoordinate(latitude: 35.0116, longitude: 135.7681),
            altitude: 1_200,
            pitch: 50
        )

        func search(_ place: String) async throws -> LandmarkCue? {
            queries.append(place)
            return result
        }
    }

    func testDisabledServicePerformsZeroSearches() async {
        let counter = CountingSearcher()
        let service = ContextualLocationSearchService(
            isEnabled: false,
            searcher: { try await counter.search($0) }
        )

        let cue = await service.lookup(placeName: "Kyoto", trackID: "t1")
        XCTAssertNil(cue)
        let queries = await counter.queries
        XCTAssertTrue(queries.isEmpty)
    }

    func testExtractsAtMostOnePlaceCandidateAndMapsExpressiveSymbols() {
        let line = "Walking through Kyoto and Osaka under the rain"
        let candidate = ContextualLocationExtractor.placeCandidate(in: line)
        XCTAssertNotNil(candidate)
        XCTAssertFalse(candidate?.contains("Walking") ?? true)
        XCTAssertFalse(candidate?.contains("rain") ?? true)

        XCTAssertEqual(ContextualLocationExtractor.expressiveSymbol(in: "dancing in the rain"), "cloud.rain")
        XCTAssertEqual(ContextualLocationExtractor.expressiveSymbol(in: "broken heart tonight"), "heart")
        XCTAssertNil(ContextualLocationExtractor.expressiveSymbol(in: "plain ordinary words"))
    }

    func testCachesLRUAndRateLimitsPerTrack() async {
        let counter = CountingSearcher()
        let service = ContextualLocationSearchService(
            isEnabled: true,
            maxCacheEntries: 2,
            maxQueriesPerTrack: 2,
            minInterval: 0,
            searcher: { try await counter.search($0) }
        )

        _ = await service.lookup(placeName: "Kyoto", trackID: "t1")
        _ = await service.lookup(placeName: "Kyoto", trackID: "t1") // cache hit
        var queries = await counter.queries
        XCTAssertEqual(queries, ["Kyoto"])

        _ = await service.lookup(placeName: "Osaka", trackID: "t1")
        _ = await service.lookup(placeName: "Seoul", trackID: "t1") // rate-limited (max 2 per track)
        queries = await counter.queries
        XCTAssertEqual(queries, ["Kyoto", "Osaka"])

        // New track resets per-track budget, and inserting "Busan" evicts oldest ("Kyoto")
        _ = await service.lookup(placeName: "Busan", trackID: "t2")
        queries = await counter.queries
        XCTAssertEqual(queries, ["Kyoto", "Osaka", "Busan"])

        // Re-looking up "Kyoto" is now a cache miss (was evicted by LRU cap 2)
        _ = await service.lookup(placeName: "Kyoto", trackID: "t2")
        queries = await counter.queries
        XCTAssertEqual(queries, ["Kyoto", "Osaka", "Busan", "Kyoto"])
    }

    func testEnrichmentProviderUsesContextualSearchOnlyWhenEnabledAndPassesOnlyPlaceName() async throws {
        let counter = CountingSearcher()
        let service = ContextualLocationSearchService(
            isEnabled: true,
            minInterval: 0,
            searcher: { try await counter.search($0) }
        )
        let track = TrackMetadata(persistentID: "t1", title: "Secret Title", artist: "Secret Artist", album: "Secret Album", duration: 120)
        let lyrics = TimedTrackLyrics(
            lines: [TimedLine(words: [
                TimedWord(text: "Meet", start: 0, end: 1),
                TimedWord(text: "me", start: 1, end: 2),
                TimedWord(text: "in", start: 2, end: 3),
                TimedWord(text: "Kyoto", start: 3, end: 4)
            ])],
            quality: .wordSynced,
            providerID: "test"
        )

        let offlineProvider = LocalRuleEnrichmentProvider()
        let offlineResult = try await offlineProvider.enrich(track: track, lyrics: lyrics)
        XCTAssertTrue(offlineResult.cues.compactMap(\.landmark).isEmpty)

        let optInProvider = LocalRuleEnrichmentProvider(contextualSearch: service)
        let optInResult = try await optInProvider.enrich(track: track, lyrics: lyrics)
        XCTAssertEqual(optInResult.cues.compactMap(\.landmark).first?.name, "Kyoto")

        let queries = await counter.queries
        XCTAssertEqual(queries, ["Kyoto"], "Must send only the detected place name, never the full line or track metadata")
    }

    func testConcurrentLookupsEnforceTrackQuotaAndSpacing() async {
        let counter = CountingSearcher()
        let service = ContextualLocationSearchService(
            isEnabled: true,
            maxCacheEntries: 16,
            maxQueriesPerTrack: 2,
            minInterval: 0.05,
            searcher: { try await counter.search($0) }
        )

        await withTaskGroup(of: LandmarkCue?.self) { group in
            for place in ["Kyoto", "Osaka", "Seoul", "Busan", "Tokyo"] {
                group.addTask {
                    await service.lookup(placeName: place, trackID: "concurrent-track")
                }
            }
            for await _ in group {}
        }

        let queries = await counter.queries
        XCTAssertLessThanOrEqual(queries.count, 2, "Concurrent lookups must not bypass maxQueriesPerTrack")
    }
}
