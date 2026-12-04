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

    func testRapidTrackChangesOnlyLatestLyricsComplete() async throws {
        let provider = OutOfOrderLyricsProvider()
        let pipeline = TrackPipeline(
            lyricsCoordinator: LyricsCoordinator(providers: [provider]),
            enrichmentProviders: [LocalRuleEnrichmentProvider()],
            cache: MemoryTrackCache()
        )
        for index in 0..<20 {
            var track = TrackMetadata.lyricsFixture
            track.persistentID = "TRACK-\(index)"
            await pipeline.start(for: track)
            if index == 0 {
                let startDeadline = ContinuousClock.now + .seconds(1)
                while await provider.startedIDs.isEmpty && ContinuousClock.now < startDeadline {
                    try? await Task.sleep(for: .milliseconds(1))
                }
                let initialStartedIDs = await provider.startedIDs
                XCTAssertEqual(initialStartedIDs, ["TRACK-0"])
            }
        }

        let reader = PipelineEventReader(stream: pipeline.events)
        do {
            _ = try await withPipelineTimeout(.seconds(1)) { () async throws -> Bool? in
                await reader.collect()
                return true
            }
        } catch is PipelineTimeoutError {
            // The bounded collection window is expected to expire after all delayed providers settle.
        }

        let providerCompletionCount = await provider.completedIDs.count
        XCTAssertEqual(providerCompletionCount, 20)
        XCTAssertEqual(reader.readyIDs, ["TRACK-19"])
        XCTAssertEqual(reader.completedIDs, ["TRACK-19"])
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

actor OutOfOrderLyricsProvider: LyricsProvider {
    let id = "out-of-order"
    let priority = 100
    private(set) var startedIDs: [String] = []
    private(set) var completedIDs: [String] = []

    func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics? {
        let trackID = track.persistentID
        startedIDs.append(trackID)
        let delay: Duration = trackID == "TRACK-0" ? .milliseconds(400) : trackID == "TRACK-19" ? .milliseconds(50) : .milliseconds(200)
        await withCheckedContinuation { continuation in
            Task {
                try? await Task.sleep(for: delay)
                continuation.resume()
            }
        }
        completedIDs.append(trackID)
        return .lyricsFixture
    }
}

private final class PipelineEventReader: @unchecked Sendable {
    private var iterator: AsyncStream<TrackPipelineEvent>.Iterator
    private(set) var readyIDs: [String] = []
    private(set) var completedIDs: [String] = []

    init(stream: AsyncStream<TrackPipelineEvent>) { iterator = stream.makeAsyncIterator() }

    func collect() async {
        while let event = await iterator.next() {
            switch event {
            case let .lyricsReady(trackID, _): readyIDs.append(trackID)
            case let .completed(trackID, _): completedIDs.append(trackID)
            case .failed: break
            }
        }
    }
}

private struct PipelineTimeoutError: Error {}

private func withPipelineTimeout<T: Sendable>(
    _ duration: Duration,
    operation: @escaping @Sendable () async throws -> T?
) async throws -> T? {
    try await withThrowingTaskGroup(of: T?.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(for: duration)
            throw PipelineTimeoutError()
        }
        defer { group.cancelAll() }
        return try await group.next() ?? nil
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
