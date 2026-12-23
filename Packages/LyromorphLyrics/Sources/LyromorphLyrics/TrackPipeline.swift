import Foundation
import LyromorphCore

public enum HybridProviderError: Error, Equatable, Sendable {
    case unconfigured
    case unauthorized
    case invalidResponse
    case invalidEndpoint
    case network(Int)
}

public struct LyricsCoordinator: Sendable {
    private let providers: [any LyricsProvider]
    private let status = HybridProviderStatus()

    public init(providers: [any LyricsProvider]) {
        self.providers = providers.sorted { $0.priority > $1.priority }
    }

    public static let zeroKeyDefault = LyricsCoordinator(providers: [LRCLIBProvider()])

    public var preferredProviderID: String? { providers.first?.id }

    public func shouldRefresh(cachedLyrics: TimedTrackLyrics) -> Bool {
        if cachedLyrics.providerID == LocalLyricsImporter.providerID {
            return false
        }
        guard let preferred = providers.first else { return false }
        let cachedPriority = providers.first { $0.id == cachedLyrics.providerID }?.priority
            ?? (cachedLyrics.providerID == "apple-ttml" ? 200 : cachedLyrics.providerID == "lrclib" ? 100 : 0)
        return preferred.priority > cachedPriority
    }

    public var appleTokenNeedsRefresh: Bool {
        get async { await status.appleTokenNeedsRefresh }
    }

    public func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics {
        for provider in providers {
            do {
                if let lyrics = try await provider.lyrics(for: track) { return lyrics }
            } catch let error as HybridProviderError {
                if provider.id == "apple-ttml", error == .unauthorized {
                    await status.markAppleTokenExpired()
                }
            } catch {
                // Provider failure falls through to the next priority.
            }
        }
        return TimedTrackLyrics(lines: [], quality: .unsynced, providerID: "none")
    }

    public func clearAppleTokenWarning() async {
        await status.clearAppleTokenWarning()
    }

    public func searchCandidates(for track: TrackMetadata) async -> [LyricsCandidate] {
        let lrclib = providers.compactMap { $0 as? LRCLIBProvider }.first ?? LRCLIBProvider()
        return (try? await lrclib.searchCandidates(for: track)) ?? []
    }
}

private actor HybridProviderStatus {
    var appleTokenNeedsRefresh = false
    func markAppleTokenExpired() { appleTokenNeedsRefresh = true }
    func clearAppleTokenWarning() { appleTokenNeedsRefresh = false }
}

public enum TrackPipelineEvent: Sendable {
    case lyricsReady(trackID: String, lyrics: TimedTrackLyrics)
    case completed(trackID: String, data: CachedTrackData)
    case failed(trackID: String, message: String)
}

public actor TrackPipeline {
    public nonisolated let events: AsyncStream<TrackPipelineEvent>
    private let continuation: AsyncStream<TrackPipelineEvent>.Continuation
    private let lyricsCoordinator: LyricsCoordinator
    private let enrichmentProviders: [any EnrichmentProvider]
    private let cache: any TrackCacheStore
    private var generation: UInt64 = 0
    private var task: Task<Void, Never>?

    public init(
        lyricsCoordinator: LyricsCoordinator = .zeroKeyDefault,
        enrichmentProviders: [any EnrichmentProvider] = [LocalRuleEnrichmentProvider()],
        cache: any TrackCacheStore = DiskTrackCacheStore()
    ) {
        self.lyricsCoordinator = lyricsCoordinator
        self.enrichmentProviders = enrichmentProviders
        self.cache = cache
        let stream = AsyncStream<TrackPipelineEvent>.makeStream(bufferingPolicy: .bufferingNewest(8))
        self.events = stream.stream
        self.continuation = stream.continuation
    }

    public func start(for track: TrackMetadata) {
        generation &+= 1
        let currentGeneration = generation
        task?.cancel()
        task = Task { [weak self] in
            guard let self else { return }
            do {
                var cached: CachedTrackData?
                if let existing = try await self.cache.load(for: track) {
                    cached = existing
                    try Task.checkCancellation()
                    await self.publish(.completed(trackID: track.persistentID, data: existing), generation: currentGeneration)
                    if !self.needsLyricsUpgrade(existing) && !self.needsEnrichmentUpgrade(existing) { return }
                }
                let lyrics: TimedTrackLyrics
                if let cached, !self.needsLyricsUpgrade(cached) {
                    lyrics = cached.lyrics
                } else {
                    lyrics = try await self.lyricsCoordinator.lyrics(for: track)
                }
                try Task.checkCancellation()
                await self.publish(.lyricsReady(trackID: track.persistentID, lyrics: lyrics), generation: currentGeneration)
                if lyrics.providerID == "none", lyrics.lines.isEmpty, lyrics.quality == .unsynced {
                    await self.publish(.failed(trackID: track.persistentID, message: "Lyrics unavailable"), generation: currentGeneration)
                    return
                }
                let enrichment = try await self.enrich(track: track, lyrics: lyrics)
                try Task.checkCancellation()
                let data = CachedTrackData(
                    lyrics: lyrics,
                    enrichment: enrichment,
                    lyricTimingOffset: cached?.lyricTimingOffset ?? 0
                )
                if self.shouldCache(data, replacing: cached) {
                    try? await self.cache.save(data, for: track)
                }
                await self.publish(.completed(trackID: track.persistentID, data: data), generation: currentGeneration)
            } catch is CancellationError {
                return
            } catch {
                await self.publish(.failed(trackID: track.persistentID, message: String(describing: error)), generation: currentGeneration)
            }
        }
    }

    public func stop() {
        generation &+= 1
        task?.cancel()
        task = nil
    }

    private func enrich(track: TrackMetadata, lyrics: TimedTrackLyrics) async throws -> TrackEnrichment {
        for provider in enrichmentProviders {
            do {
                return try await provider.enrich(track: track, lyrics: lyrics)
            } catch {
                continue
            }
        }
        return TrackEnrichment(cues: [], providerID: "none")
    }

    private nonisolated func needsLyricsUpgrade(_ cached: CachedTrackData) -> Bool {
        lyricsCoordinator.shouldRefresh(cachedLyrics: cached.lyrics)
    }

    private nonisolated func needsEnrichmentUpgrade(_ cached: CachedTrackData) -> Bool {
        enrichmentProviders.contains { $0.id == "llm" } && cached.enrichment.providerID != "llm"
    }

    private nonisolated func shouldCache(_ data: CachedTrackData, replacing cached: CachedTrackData?) -> Bool {
        guard let cached else { return true }
        if needsLyricsUpgrade(cached), data.lyrics.providerID != lyricsCoordinator.preferredProviderID { return false }
        if needsEnrichmentUpgrade(cached), data.enrichment.providerID != "llm" { return false }
        return true
    }

    private func publish(_ event: TrackPipelineEvent, generation eventGeneration: UInt64) {
        guard generation == eventGeneration, !Task.isCancelled else { return }
        continuation.yield(event)
    }
}
