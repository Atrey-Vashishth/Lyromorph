import AppKit
import Foundation
import LyromorphCore
import QuartzCore

public actor MultiSourceMusicScripting: MusicScripting {
    private enum SourceKind: Sendable {
        case appleMusic
        case spotify
    }

    private static let resolutionCacheTTL: TimeInterval = 0.15

    private let appleMusic: any MusicScripting
    private let spotify: any MusicScripting
    private var preference: PlaybackSourcePreference
    private var lastActive: SourceKind = .appleMusic
    private var cachedResolution: (kind: SourceKind, at: TimeInterval)?

    public init(
        appleMusic: any MusicScripting = MusicScriptingClient(),
        spotify: any MusicScripting = SpotifyScriptingClient(),
        preference: PlaybackSourcePreference = .auto
    ) {
        self.appleMusic = appleMusic
        self.spotify = spotify
        self.preference = preference
    }

    public func setPreference(_ preference: PlaybackSourcePreference) {
        self.preference = preference
        self.cachedResolution = nil
    }

    public func permissionStatus() async -> PermissionStatus {
        switch preference {
        case .appleMusic:
            return await appleMusic.permissionStatus()
        case .spotify:
            return await spotify.permissionStatus()
        case .auto:
            let apple = await appleMusic.permissionStatus()
            if apple == .granted { return .granted }
            let spot = await spotify.permissionStatus()
            if spot == .granted { return .granted }
            if apple == .notDetermined || spot == .notDetermined { return .notDetermined }
            if apple == .denied && spot == .denied { return .denied }
            return apple == .unknown ? spot : apple
        }
    }

    public func requestPermission() async -> PermissionStatus {
        switch preference {
        case .appleMusic:
            return await appleMusic.requestPermission()
        case .spotify:
            return await spotify.requestPermission()
        case .auto:
            let apple = await appleMusic.requestPermission()
            let spotifyRunning = !NSRunningApplication.runningApplications(
                withBundleIdentifier: SpotifyScriptingClient.spotifyBundleIdentifier
            ).isEmpty
            if spotifyRunning || apple != .granted {
                let spotStatus = await spotify.permissionStatus()
                if spotStatus == .notDetermined || apple != .granted {
                    let spot = await spotify.requestPermission()
                    if apple == .granted || spot == .granted { return .granted }
                    return apple
                }
            }
            return apple
        }
    }

    public func playerPosition() async throws -> TimeInterval {
        let source = await resolveSource()
        return try await client(for: source).playerPosition()
    }

    public func playerState() async throws -> PlaybackState {
        let source = await resolveSource()
        return try await client(for: source).playerState()
    }

    public func currentTrack() async throws -> TrackMetadata? {
        let source = await resolveSource()
        return try await client(for: source).currentTrack()
    }

    public func artworkData() async throws -> Data? {
        let source = await resolveSource()
        return try await client(for: source).artworkData()
    }

    public func playPause() async throws {
        let source = await resolveSource()
        try await client(for: source).playPause()
    }

    public func nextTrack() async throws {
        let source = await resolveSource()
        try await client(for: source).nextTrack()
    }

    public func previousTrack() async throws {
        let source = await resolveSource()
        try await client(for: source).previousTrack()
    }

    public func seek(to seconds: TimeInterval) async throws {
        let source = await resolveSource()
        try await client(for: source).seek(to: seconds)
    }

    public func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws {
        let source = await resolveSource()
        try await client(for: source).setFavorited(favorited, forTrackID: trackID)
    }

    public func soundVolume() async throws -> Int {
        let source = await resolveSource()
        return try await client(for: source).soundVolume()
    }

    public func setSoundVolume(_ volume: Int) async throws {
        let source = await resolveSource()
        try await client(for: source).setSoundVolume(volume)
    }

    public func pause() async throws {
        let source = await resolveSource()
        try await client(for: source).pause()
    }

    private func client(for kind: SourceKind) -> any MusicScripting {
        switch kind {
        case .appleMusic: appleMusic
        case .spotify: spotify
        }
    }

    private func resolveSource() async -> SourceKind {
        switch preference {
        case .appleMusic:
            lastActive = .appleMusic
            return .appleMusic
        case .spotify:
            lastActive = .spotify
            return .spotify
        case .auto:
            let now = CACurrentMediaTime()
            if let cached = cachedResolution, (now - cached.at) < Self.resolutionCacheTTL {
                return cached.kind
            }
            let appleState = await safeState(for: appleMusic)
            if appleState == .playing {
                lastActive = .appleMusic
                cachedResolution = (.appleMusic, now)
                return .appleMusic
            }
            let spotifyState = await safeState(for: spotify)
            if spotifyState == .playing {
                lastActive = .spotify
                cachedResolution = (.spotify, now)
                return .spotify
            }
            if appleState == .paused && spotifyState != .paused {
                lastActive = .appleMusic
                cachedResolution = (.appleMusic, now)
                return .appleMusic
            }
            if spotifyState == .paused && appleState != .paused {
                lastActive = .spotify
                cachedResolution = (.spotify, now)
                return .spotify
            }
            cachedResolution = (lastActive, now)
            return lastActive
        }
    }

    private func safeState(for client: any MusicScripting) async -> PlaybackState {
        guard await client.permissionStatus() == .granted else { return .stopped }
        return (try? await client.playerState()) ?? .stopped
    }
}
