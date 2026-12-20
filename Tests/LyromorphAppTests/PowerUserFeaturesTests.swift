import XCTest
import AppKit
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge
import LyromorphLyrics

@MainActor
final class PowerUserFeaturesTests: XCTestCase {
    private func makeHarness(
        track: TrackMetadata?,
        state: PlaybackState = .playing,
        position: TimeInterval = 2.0,
        powerState: PowerState = PowerState(isOnBattery: false, isLowPowerMode: false),
        suiteSuffix: String = UUID().uuidString
    ) -> (model: AppModel, root: URL, cacheDir: URL, legacyCacheDir: URL, defaults: UserDefaults, legacyDefaults: UserDefaults, suiteName: String, legacySuiteName: String) {
        let root = FileManager.default.temporaryDirectory.appending(path: "lyromorph-pu-\(UUID().uuidString)", directoryHint: .isDirectory)
        let cacheDir = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacyCacheDir = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let suiteName = "LyromorphPowerUserTests.\(suiteSuffix)"
        let legacySuiteName = "LuminaPowerUserTests.\(suiteSuffix)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let legacyDefaults = UserDefaults(suiteName: legacySuiteName)!
        legacyDefaults.removePersistentDomain(forName: legacySuiteName)
        let scripting = PowerUserMockMusicScripting(track: track, state: state, position: position)
        let music = MusicPlaybackCoordinator(scripting: scripting)
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacyDefaults,
            musicCoordinator: music,
            cacheDirectory: cacheDir,
            legacyCacheDirectory: legacyCacheDir,
            powerStateMonitor: PowerStateMonitor { powerState }
        )
        return (model, root, cacheDir, legacyCacheDir, defaults, legacyDefaults, suiteName, legacySuiteName)
    }

    func testLyricTimingOffsetClampsPersistsAndShiftsFrameState() async throws {
        let track = TrackMetadata(
            persistentID: "PU-OFFSET-1",
            title: "Clockwork",
            artist: "Lyromorph",
            album: "Sync",
            duration: 180
        )
        let lyrics = TimedTrackLyrics(
            lines: [
                TimedLine(
                    words: [TimedWord(text: "Tick", start: 1.0, end: 3.0)],
                    start: 1.0,
                    end: 3.0
                )
            ],
            quality: .wordSynced,
            providerID: "lrclib"
        )
        let h = makeHarness(track: track, position: 2.0)
        defer {
            h.model.controlWindow.window?.close()
            h.defaults.removePersistentDomain(forName: h.suiteName)
            h.legacyDefaults.removePersistentDomain(forName: h.legacySuiteName)
            try? FileManager.default.removeItem(at: h.root)
        }

        let cache = DiskTrackCacheStore(directory: h.cacheDir, legacyDirectory: h.legacyCacheDir)
        try await cache.save(
            CachedTrackData(
                lyrics: lyrics,
                enrichment: TrackEnrichment(cues: [], providerID: "local-rules"),
                lyricTimingOffset: 0
            ),
            for: track
        )

        _ = NSApplication.shared
        await h.model.start()
        defer { Task { await h.model.stop() } }

        let deadline = ContinuousClock.now + .seconds(2)
        while h.model.frameState.lyrics == nil && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertNotNil(h.model.frameState.lyrics)

        await h.model.setLyricTimingOffset(5.0)
        XCTAssertEqual(h.model.currentLyricTimingOffset, 2.0, accuracy: 0.0001)

        await h.model.setLyricTimingOffset(-0.25)
        XCTAssertEqual(h.model.currentLyricTimingOffset, -0.25, accuracy: 0.0001)

        let shiftedFrame = h.model.frameState(for: CGSize(width: 800, height: 600))
        XCTAssertEqual(shiftedFrame.lyrics?.lines[0].start ?? -1, 0.75, accuracy: 0.0001)
        XCTAssertEqual(shiftedFrame.lyrics?.lines[0].words[0].end ?? -1, 2.75, accuracy: 0.0001)

        // Reload in a fresh AppModel backed by the same cache directory
        let reloaded = AppModel(
            defaults: h.defaults,
            legacyDefaults: h.legacyDefaults,
            musicCoordinator: MusicPlaybackCoordinator(scripting: PowerUserMockMusicScripting(track: track, state: .playing, position: 2.0)),
            cacheDirectory: h.cacheDir,
            legacyCacheDirectory: h.legacyCacheDir
        )
        defer { reloaded.controlWindow.window?.close() }
        await reloaded.start()
        defer { Task { await reloaded.stop() } }

        let reloadDeadline = ContinuousClock.now + .seconds(2)
        while reloaded.frameState.lyrics == nil && ContinuousClock.now < reloadDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(reloaded.currentLyricTimingOffset, -0.25, accuracy: 0.0001)
    }

    func testLocalLRCImportPersistsUserImportedAndResistsDowngrade() async throws {
        let track = TrackMetadata(
            persistentID: "PU-IMPORT-1",
            title: "Imported Song",
            artist: "Local Artist",
            album: "Files",
            duration: 120
        )
        let h = makeHarness(track: track, position: 1.5)
        defer {
            h.model.controlWindow.window?.close()
            h.defaults.removePersistentDomain(forName: h.suiteName)
            h.legacyDefaults.removePersistentDomain(forName: h.legacySuiteName)
            try? FileManager.default.removeItem(at: h.root)
        }

        _ = NSApplication.shared
        await h.model.start()
        defer { Task { await h.model.stop() } }

        let deadline = ContinuousClock.now + .seconds(2)
        while h.model.playback.track == nil && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        let lrcURL = h.root.appending(path: "imported.lrc")
        try FileManager.default.createDirectory(at: h.root, withIntermediateDirectories: true)
        try Data("[00:01.00] Custom local line\n[00:04.00] Second local line\n".utf8).write(to: lrcURL)

        try await h.model.importLocalLyrics(from: lrcURL)
        XCTAssertEqual(h.model.frameState.lyrics?.providerID, LocalLyricsImporter.providerID)
        XCTAssertTrue(h.model.importLyricsStatus.contains("imported.lrc"))

        let cache = DiskTrackCacheStore(directory: h.cacheDir, legacyDirectory: h.legacyCacheDir)
        let saved = try await cache.load(for: track)
        XCTAssertEqual(saved?.lyrics.providerID, LocalLyricsImporter.providerID)

        // Enabling Apple TTML must not overwrite user-imported cached lyrics
        let coordinator = LyricsCoordinator(providers: [
            AppPowerUserStubLyricsProvider(id: "apple-ttml", priority: 200)
        ])
        XCTAssertFalse(coordinator.shouldRefresh(cachedLyrics: saved!.lyrics))
    }

    func testSceneProfileCRUDAndBuiltInApplication() {
        let h = makeHarness(track: nil)
        defer {
            h.defaults.removePersistentDomain(forName: h.suiteName)
            h.legacyDefaults.removePersistentDomain(forName: h.legacySuiteName)
            try? FileManager.default.removeItem(at: h.root)
        }

        XCTAssertEqual(h.model.allSceneProfiles.count, SceneProfile.builtInProfiles.count)
        let neon = SceneProfile.builtInProfiles.first { $0.name == "Neon Drive" }!
        h.model.applySceneProfile(neon)
        XCTAssertEqual(h.model.settings.selectedTheme, neon.theme)
        XCTAssertEqual(h.model.settings.backgroundMode, neon.backgroundMode)
        XCTAssertEqual(h.model.settings.edgeGlow.animationStyle, neon.edgeGlowStyle)

        XCTAssertNil(h.model.saveCurrentAsSceneProfile(name: "   "))
        let saved = h.model.saveCurrentAsSceneProfile(name: "My Desk")
        XCTAssertNotNil(saved)
        XCTAssertEqual(saved?.isBuiltIn, false)
        XCTAssertEqual(h.model.settings.customSceneProfiles.count, 1)

        // Deleting a built-in profile is a no-op
        h.model.deleteSceneProfile(id: neon.id)
        XCTAssertEqual(h.model.allSceneProfiles.count, SceneProfile.builtInProfiles.count + 1)

        // Deleting custom profile removes it
        h.model.deleteSceneProfile(id: saved!.id)
        XCTAssertTrue(h.model.settings.customSceneProfiles.isEmpty)
    }

    func testAudioGainScalesLiveSnapshotAndLeavesFallbackUntouched() {
        let h = makeHarness(track: nil)
        defer {
            h.defaults.removePersistentDomain(forName: h.suiteName)
            h.legacyDefaults.removePersistentDomain(forName: h.legacySuiteName)
            try? FileManager.default.removeItem(at: h.root)
        }

        h.model.settings.audioGain = AudioGainSettings(sensitivity: 2.0, noiseGate: 0.1)
        let live = AudioEnergySnapshot(
            bass: 0.3,
            mid: 0.05,
            treble: 0.4,
            rms: 0.2,
            onsetPulse: 0.08,
            isFallbackAmbient: false,
            sampledAt: 1.0
        )
        h.model.handleAudioSnapshotForTesting(live)
        XCTAssertEqual(h.model.frameState.audio.bass, 0.6, accuracy: 0.0001)
        XCTAssertEqual(h.model.frameState.audio.mid, 0, accuracy: 0.0001)
        XCTAssertEqual(h.model.frameState.audio.treble, 0.8, accuracy: 0.0001)
        XCTAssertEqual(h.model.frameState.audio.onsetPulse, 0, accuracy: 0.0001)

        let fallback = AudioEnergySnapshot(
            bass: 0.2,
            mid: 0.15,
            treble: 0.1,
            rms: 0.18,
            onsetPulse: 0.05,
            isFallbackAmbient: true,
            sampledAt: 2.0
        )
        h.model.handleAudioSnapshotForTesting(fallback)
        XCTAssertEqual(h.model.frameState.audio, fallback)
    }

    func testPowerStateMonitorDrivesTargetFPSAndDiagnosticsSnapshot() {
        let batteryHarness = makeHarness(
            track: nil,
            powerState: PowerState(isOnBattery: true, isLowPowerMode: false)
        )
        let acHarness = makeHarness(
            track: nil,
            powerState: PowerState(isOnBattery: false, isLowPowerMode: false)
        )
        defer {
            for h in [batteryHarness, acHarness] {
                h.defaults.removePersistentDomain(forName: h.suiteName)
                h.legacyDefaults.removePersistentDomain(forName: h.legacySuiteName)
                try? FileManager.default.removeItem(at: h.root)
            }
        }

        batteryHarness.model.settings.batterySaverFramePacing = true
        batteryHarness.model.settings.showDiagnosticsHUD = true
        let batteryFrame = batteryHarness.model.frameState(for: CGSize(width: 800, height: 600))
        XCTAssertEqual(batteryFrame.targetFPS, 30)
        XCTAssertEqual(batteryFrame.diagnostics?.targetFPS, 30)
        XCTAssertEqual(batteryFrame.diagnostics?.powerMode, "Battery")

        batteryHarness.model.settings.batterySaverFramePacing = false
        let unthrottledFrame = batteryHarness.model.frameState(for: CGSize(width: 800, height: 600))
        XCTAssertEqual(unthrottledFrame.targetFPS, 60)

        acHarness.model.settings.showDiagnosticsHUD = false
        let acFrame = acHarness.model.frameState(for: CGSize(width: 800, height: 600))
        XCTAssertEqual(acFrame.targetFPS, 60)
        XCTAssertNil(acFrame.diagnostics)
    }

    func testActiveMenuBarTickerHonorsTogglePlaybackAndTruncation() async throws {
        let track = TrackMetadata(
            persistentID: "PU-TICKER-1",
            title: "Long Line",
            artist: "Singer",
            album: "Album",
            duration: 120
        )
        let longText = "This is a deliberately long lyric line that should truncate in the menu bar"
        let lyrics = TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: longText, start: 0, end: 10)], start: 0, end: 10)],
            quality: .lineInterpolated,
            providerID: "lrclib"
        )
        let h = makeHarness(track: track, state: .playing, position: 2.0)
        defer {
            h.model.controlWindow.window?.close()
            h.defaults.removePersistentDomain(forName: h.suiteName)
            h.legacyDefaults.removePersistentDomain(forName: h.legacySuiteName)
            try? FileManager.default.removeItem(at: h.root)
        }

        let cache = DiskTrackCacheStore(directory: h.cacheDir, legacyDirectory: h.legacyCacheDir)
        try await cache.save(
            CachedTrackData(lyrics: lyrics, enrichment: TrackEnrichment(cues: [], providerID: "local-rules")),
            for: track
        )

        _ = NSApplication.shared
        await h.model.start()
        defer { Task { await h.model.stop() } }

        let deadline = ContinuousClock.now + .seconds(2)
        while h.model.frameState.lyrics == nil && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        XCTAssertNil(h.model.activeMenuBarTicker)
        h.model.settings.showMenuBarLyricTicker = true
        let ticker = h.model.activeMenuBarTicker
        XCTAssertNotNil(ticker)
        XCTAssertLessThanOrEqual(ticker?.count ?? 999, 36)
        XCTAssertTrue(ticker?.hasSuffix("…") == true)
    }
}

private actor PowerUserMockMusicScripting: MusicScripting {
    let track: TrackMetadata?
    let state: PlaybackState
    let position: TimeInterval

    init(track: TrackMetadata?, state: PlaybackState, position: TimeInterval) {
        self.track = track
        self.state = state
        self.position = position
    }

    func playerPosition() async throws -> TimeInterval { position }
    func playerState() async throws -> PlaybackState { state }
    func currentTrack() async throws -> TrackMetadata? { track }
    func artworkData() async throws -> Data? { nil }
    func permissionStatus() async -> PermissionStatus { .granted }
    func requestPermission() async -> PermissionStatus { .granted }
    func playPause() async throws {}
    func nextTrack() async throws {}
    func previousTrack() async throws {}
    func seek(to seconds: TimeInterval) async throws {}
}

private struct AppPowerUserStubLyricsProvider: LyricsProvider {
    let id: String
    let priority: Int
    func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics? { nil }
}
