import Foundation
import XCTest
@testable import LyromorphMusicBridge
import LyromorphCore

final class MultiSourceAndSpotifyTests: XCTestCase {
    func testSpotifyDurationAndStateParsing() {
        XCTAssertEqual(SpotifyScriptingClient.normalizeDurationSeconds(215_000), 215, accuracy: 0.001)
        XCTAssertEqual(SpotifyScriptingClient.normalizeDurationSeconds(215), 215, accuracy: 0.001)
        XCTAssertEqual(SpotifyScriptingClient.normalizeDurationSeconds(-5), 0, accuracy: 0.001)
        XCTAssertEqual(SpotifyScriptingClient.parseSpotifyState(0x6B505350), .playing)
        XCTAssertEqual(SpotifyScriptingClient.parseSpotifyState(0x6B505370), .paused)
        XCTAssertEqual(SpotifyScriptingClient.parseSpotifyState(0), .stopped)
    }

    func testSpotifyNotificationParsing() {
        let event = MusicNotificationObserver.parseSpotify(userInfo: [
            "Player State": "Playing",
            "Name": "Night Drive",
            "Artist": "Synthwave",
            "Album": "Neon",
            "Track ID": "spotify:track:abc123",
            "Duration": 195_000,
            "Playback Position": 42.5
        ])
        XCTAssertEqual(event?.state, .playing)
        XCTAssertEqual(event?.track?.persistentID, "spotify:track:abc123")
        XCTAssertEqual(event?.track?.duration ?? 0, 195, accuracy: 0.001)
        XCTAssertEqual(event?.position ?? 0, 42.5, accuracy: 0.001)
    }

    func testMultiSourceAutoRoutingAndExplicitPreferences() async throws {
        let apple = StubSourceClient(name: "apple", state: .paused, permission: .granted)
        let spotify = StubSourceClient(name: "spotify", state: .playing, permission: .granted)
        let multi = MultiSourceMusicScripting(appleMusic: apple, spotify: spotify, preference: .auto)

        let autoTrack = try await multi.currentTrack()
        XCTAssertEqual(autoTrack?.title, "spotify")

        await multi.setPreference(.appleMusic)
        let appleTrack = try await multi.currentTrack()
        XCTAssertEqual(appleTrack?.title, "apple")

        await multi.setPreference(.spotify)
        let spotifyTrack = try await multi.currentTrack()
        XCTAssertEqual(spotifyTrack?.title, "spotify")
    }

    func testMultiSourceVolumeAndPauseRouting() async throws {
        let apple = StubSourceClient(name: "apple", state: .paused, permission: .granted)
        let spotify = StubSourceClient(name: "spotify", state: .playing, permission: .granted)
        let multi = MultiSourceMusicScripting(appleMusic: apple, spotify: spotify, preference: .auto)

        let initialVolume = try await multi.soundVolume()
        XCTAssertEqual(initialVolume, 80)
        try await multi.setSoundVolume(35)
        let updatedVolume = await spotify.lastVolume
        XCTAssertEqual(updatedVolume, 35)
        try await multi.pause()
        let pauseCalls = await spotify.pauseCalls
        XCTAssertEqual(pauseCalls, 1)

        let engine = PlaybackSyncEngine(scripting: multi)
        let engineVol = try await engine.soundVolume()
        XCTAssertEqual(engineVol, 35)
        try await engine.setSoundVolume(50)
        let afterEngineSet = await spotify.lastVolume
        XCTAssertEqual(afterEngineSet, 50)
        try await engine.pause()
        let afterEnginePause = await spotify.pauseCalls
        XCTAssertEqual(afterEnginePause, 2)
    }
}

private actor StubSourceClient: MusicScripting {
    let name: String
    var state: PlaybackState
    var permission: PermissionStatus
    var lastVolume = 80
    var pauseCalls = 0

    init(name: String, state: PlaybackState, permission: PermissionStatus) {
        self.name = name
        self.state = state
        self.permission = permission
    }

    func playerPosition() async throws -> TimeInterval { 10 }
    func playerState() async throws -> PlaybackState { state }
    func currentTrack() async throws -> TrackMetadata? {
        TrackMetadata(persistentID: name, title: name, artist: name, album: name, duration: 180)
    }
    func artworkData() async throws -> Data? { nil }
    func permissionStatus() async -> PermissionStatus { permission }
    func requestPermission() async -> PermissionStatus { permission }
    func playPause() async throws {}
    func nextTrack() async throws {}
    func previousTrack() async throws {}
    func seek(to seconds: TimeInterval) async throws {}
    func soundVolume() async throws -> Int { lastVolume }
    func setSoundVolume(_ volume: Int) async throws { lastVolume = volume }
    func pause() async throws { pauseCalls += 1 }
}
