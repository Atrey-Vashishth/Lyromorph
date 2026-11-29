import SwiftUI

public protocol PlaybackSource: Sendable {
    var snapshots: AsyncStream<PlaybackSnapshot> { get }
    func currentSnapshot() async -> PlaybackSnapshot
}

public protocol LyricsProvider: Sendable {
    var id: String { get }
    var priority: Int { get }
    func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics?
}

public protocol EnrichmentProvider: Sendable {
    var id: String { get }
    func enrich(track: TrackMetadata, lyrics: TimedTrackLyrics) async throws -> TrackEnrichment
}

public protocol TrackCacheStore: Sendable {
    func load(for track: TrackMetadata) async throws -> CachedTrackData?
    func save(_ data: CachedTrackData, for track: TrackMetadata) async throws
    func clear() async throws
}

@MainActor
public protocol VisualizerTheme: View, Sendable {
    var id: String { get }
    var displayName: String { get }
    var state: VisualizerFrameState { get }
}
