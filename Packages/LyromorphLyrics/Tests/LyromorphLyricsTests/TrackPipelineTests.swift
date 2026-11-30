import XCTest
@testable import LyromorphLyrics
import LyromorphCore

final class TrackPipelineTests: XCTestCase {
    func testProviderPriorityAndUnauthorizedFallback() async throws {
        let coordinator = LyricsCoordinator(providers: [
            StubLyricsProvider(id: "fallback", priority: 100, result: .lyricsFixture),
            StubLyricsProvider(id: "apple-ttml", priority: 200, error: HybridProviderError.unauthorized)
        ])
        let lyrics = try await coordinator.lyrics(for: .lyricsFixture)
        XCTAssertEqual(lyrics.providerID, "fixture")
        let needsRefresh = await coordinator.appleTokenNeedsRefresh
        XCTAssertTrue(needsRefresh)
    }

    func testTransientEmptyLyricsAreNotCached() async throws {
        let cache = MemoryTrackCache()
        let pipeline = TrackPipeline(
            lyricsCoordinator: LyricsCoordinator(providers: [StubLyricsProvider(id: "offline", priority: 100, result: nil)]),
            enrichmentProviders: [LocalRuleEnrichmentProvider()],
            cache: cache
        )
        await pipeline.start(for: .lyricsFixture)
        try? await Task.sleep(for: .milliseconds(50))
        let cached = try await cache.load(for: .lyricsFixture)
        XCTAssertNil(cached)
        await pipeline.stop()
    }

    func testHigherPriorityProviderRefreshesCachedFallback() async throws {
        let cache = MemoryTrackCache()
        try await cache.save(.lyricsFixture, for: .lyricsFixture)
        var upgradedLyrics = TimedTrackLyrics.lyricsFixture
        upgradedLyrics.providerID = "apple-ttml"
        let provider = StubLyricsProvider(id: "apple-ttml", priority: 200, result: upgradedLyrics, delay: .milliseconds(150))
        let pipeline = TrackPipeline(
            lyricsCoordinator: LyricsCoordinator(providers: [provider]),
            enrichmentProviders: [LocalRuleEnrichmentProvider()],
            cache: cache
        )
        await pipeline.start(for: .lyricsFixture)
        let deadline = ContinuousClock.now + .seconds(2)
        var cached = try await cache.load(for: .lyricsFixture)
        while cached?.lyrics.providerID != "apple-ttml" && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
            cached = try await cache.load(for: .lyricsFixture)
        }
        XCTAssertEqual(cached?.lyrics.providerID, "apple-ttml")
        await pipeline.stop()
    }

    func testLowerPriorityProviderDoesNotDowngradeCachedAppleTTML() async throws {
        let cache = MemoryTrackCache()
        var appleLyrics = TimedTrackLyrics.lyricsFixture
        appleLyrics.providerID = "apple-ttml"
        let cachedData = CachedTrackData(lyrics: appleLyrics, enrichment: CachedTrackData.lyricsFixture.enrichment)
        try await cache.save(cachedData, for: .lyricsFixture)
        let provider = StubLyricsProvider(id: "lrclib", priority: 100, result: .lyricsFixture)
        let pipeline = TrackPipeline(
            lyricsCoordinator: LyricsCoordinator(providers: [provider]),
            enrichmentProviders: [LocalRuleEnrichmentProvider()],
            cache: cache
        )
        await pipeline.start(for: .lyricsFixture)
        try? await Task.sleep(for: .milliseconds(80))
        let cached = try await cache.load(for: .lyricsFixture)
        XCTAssertEqual(cached?.lyrics.providerID, "apple-ttml")
        let calls = await provider.callCount
        XCTAssertEqual(calls, 0)
        await pipeline.stop()
    }

    func testEnrichmentUpgradePreservesHigherPriorityCachedLyrics() async throws {
        let cache = MemoryTrackCache()
        var appleLyrics = TimedTrackLyrics.lyricsFixture
        appleLyrics.providerID = "apple-ttml"
        let cachedData = CachedTrackData(lyrics: appleLyrics, enrichment: CachedTrackData.lyricsFixture.enrichment)
        try await cache.save(cachedData, for: .lyricsFixture)
        let provider = StubLyricsProvider(id: "lrclib", priority: 100, result: .lyricsFixture)
        let pipeline = TrackPipeline(
            lyricsCoordinator: LyricsCoordinator(providers: [provider]),
            enrichmentProviders: [StubEnrichmentProvider(id: "llm")],
            cache: cache
        )
        await pipeline.start(for: .lyricsFixture)
        let deadline = ContinuousClock.now + .seconds(2)
        var cached = try await cache.load(for: .lyricsFixture)
        while cached?.enrichment.providerID != "llm" && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
            cached = try await cache.load(for: .lyricsFixture)
        }
        XCTAssertEqual(cached?.lyrics.providerID, "apple-ttml")
        XCTAssertEqual(cached?.enrichment.providerID, "llm")
        let calls = await provider.callCount
        XCTAssertEqual(calls, 0)
        await pipeline.stop()
    }

    func testTrackChangeCancellationSuppressesStaleEvents() async throws {
        let provider = SlowLyricsProvider()
        let pipeline = TrackPipeline(
            lyricsCoordinator: LyricsCoordinator(providers: [provider]),
            enrichmentProviders: [LocalRuleEnrichmentProvider()],
            cache: MemoryTrackCache()
        )
        var first = TrackMetadata.lyricsFixture
        first.persistentID = "FIRST"
        var second = TrackMetadata.lyricsFixture
        second.persistentID = "SECOND"
        await pipeline.start(for: first)
        await pipeline.start(for: second)
        try? await Task.sleep(for: .milliseconds(350))

        var iterator = pipeline.events.makeAsyncIterator()
        let firstEvent = await iterator.next()
        if case let .lyricsReady(trackID, _)? = firstEvent {
            XCTAssertEqual(trackID, "SECOND")
        } else {
            XCTFail("Expected partial lyrics for second track")
        }
        let secondEvent = await iterator.next()
        if case let .completed(trackID, _)? = secondEvent {
            XCTAssertEqual(trackID, "SECOND")
        } else {
            XCTFail("Expected completion for second track")
        }
        await pipeline.stop()
    }
}

actor StubLyricsProvider: LyricsProvider {
    let id: String
    let priority: Int
    let result: TimedTrackLyrics?
    let error: Error?
    let delay: Duration?
    var callCount = 0

    init(id: String, priority: Int, result: TimedTrackLyrics? = nil, error: Error? = nil, delay: Duration? = nil) {
        self.id = id
        self.priority = priority
        self.result = result
        self.error = error
        self.delay = delay
    }

    func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics? {
        callCount += 1
        if let delay { try? await Task.sleep(for: delay) }
        if let error { throw error }
        return result
    }
}

actor StubEnrichmentProvider: EnrichmentProvider {
    let id: String
    init(id: String) { self.id = id }
    func enrich(track: TrackMetadata, lyrics: TimedTrackLyrics) async throws -> TrackEnrichment {
        TrackEnrichment(cues: [], providerID: id)
    }
}

actor SlowLyricsProvider: LyricsProvider {
    let id = "slow"
    let priority = 100
    func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics? {
        try? await Task.sleep(for: .milliseconds(150))
        return .lyricsFixture
    }
}

actor MemoryTrackCache: TrackCacheStore {
    var values: [String: CachedTrackData] = [:]
    func load(for track: TrackMetadata) async throws -> CachedTrackData? { values[track.persistentID] }
    func save(_ data: CachedTrackData, for track: TrackMetadata) async throws { values[track.persistentID] = data }
    func clear() async throws { values.removeAll() }
}

extension TimedTrackLyrics {
    static let lyricsFixture = TimedTrackLyrics(
        lines: [TimedLine(words: [TimedWord(text: "hello", start: 0, end: 1)])],
        quality: .wordSynced,
        providerID: "fixture"
    )
}
