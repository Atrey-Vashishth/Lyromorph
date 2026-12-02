import XCTest
import AppKit
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge
import LyromorphLyrics

@MainActor
final class PipelineObserverTests: XCTestCase {
    func testStartupDeliversCachedLyricsWithoutTerminatingObserver() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacyDirectory = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let track = TrackMetadata(
            persistentID: "PIPELINE-OBSERVER-TEST",
            title: "Observer Test",
            artist: "Lyromorph",
            album: "Test Album",
            duration: 120
        )
        let expectedLyrics = TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: "hello", start: 0, end: 1)])],
            quality: .wordSynced,
            providerID: "fixture"
        )
        let cache = DiskTrackCacheStore(directory: directory, legacyDirectory: legacyDirectory)
        try await cache.save(
            CachedTrackData(
                cachedAt: Date(timeIntervalSince1970: 1_700_000_000),
                lyrics: expectedLyrics,
                enrichment: TrackEnrichment(cues: [], providerID: "fixture")
            ),
            for: track
        )
        let defaults = UserDefaults(suiteName: "LyromorphPipelineObserverTests")!
        defaults.removePersistentDomain(forName: "LyromorphPipelineObserverTests")
        let legacy = UserDefaults(suiteName: "LuminaPipelineObserverTests")!
        legacy.removePersistentDomain(forName: "LuminaPipelineObserverTests")
        let music = MusicPlaybackCoordinator(scripting: ObserverMockMusicScripting(track: track))
        let model = AppModel(defaults: defaults, legacyDefaults: legacy, musicCoordinator: music, cacheDirectory: directory, legacyCacheDirectory: legacyDirectory)
        defer { model.controlWindow.window?.close() }

        _ = NSApplication.shared
        await model.start()
        let deadline = ContinuousClock.now + .seconds(2)
        while model.frameState.lyrics == nil && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        XCTAssertEqual(model.frameState.lyrics, expectedLyrics)
        await music.stop()
    }
}

private actor ObserverMockMusicScripting: MusicScripting {
    let track: TrackMetadata
    init(track: TrackMetadata) { self.track = track }

    func playerPosition() async throws -> TimeInterval { 0 }
    func playerState() async throws -> PlaybackState { .playing }
    func currentTrack() async throws -> TrackMetadata? { track }
    func artworkData() async throws -> Data? { nil }
    func permissionStatus() async -> PermissionStatus { .granted }
    func requestPermission() async -> PermissionStatus { .granted }
    func playPause() async throws {}
    func nextTrack() async throws {}
    func previousTrack() async throws {}
    func seek(to seconds: TimeInterval) async throws {}
}
