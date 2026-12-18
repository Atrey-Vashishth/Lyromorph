import Foundation
import LyromorphCore
import LyromorphMusicBridge

actor PermissionScripting: MusicScripting {
    private(set) var currentTrackCalls = 0
    private(set) var positionCalls = 0
    private(set) var seekCalls = 0
    private(set) var playPauseCalls = 0
    private(set) var nextTrackCalls = 0
    private(set) var previousTrackCalls = 0
    private(set) var lastSeek: TimeInterval?
    private(set) var favoriteWriteCalls = 0
    private(set) var lastFavoriteTrackID: String?
    private(set) var lastFavoriteValue: Bool?
    private var status: PermissionStatus = .notDetermined
    private var track: TrackMetadata?
    private var transportError: Error?
    private var permissionDelay: Duration?
    private var favoriteWriteDelay: Duration?
    private var favoriteWriteError: Error?

    func setTransportError(_ error: Error?) { transportError = error }
    func setPermissionDelay(_ delay: Duration?) { permissionDelay = delay }
    func setTrack(_ track: TrackMetadata?) { self.track = track }
    func setFavoriteValue(_ favorited: Bool) { track?.isFavorited = favorited }
    func setFavoriteWriteDelay(_ delay: Duration?) { favoriteWriteDelay = delay }
    func setFavoriteWriteError(_ error: Error?) { favoriteWriteError = error }

    func playerPosition() async throws -> TimeInterval {
        positionCalls += 1
        return 0
    }

    func playerState() async throws -> PlaybackState { .playing }

    func currentTrack() async throws -> TrackMetadata? {
        currentTrackCalls += 1
        return track
    }

    func artworkData() async throws -> Data? { nil }

    func permissionStatus() async -> PermissionStatus {
        if let permissionDelay { try? await Task.sleep(for: permissionDelay) }
        return status
    }

    func requestPermission() async -> PermissionStatus {
        status = .granted
        return status
    }

    func playPause() async throws {
        playPauseCalls += 1
        if let transportError { throw transportError }
    }

    func nextTrack() async throws {
        nextTrackCalls += 1
        if let transportError { throw transportError }
    }

    func previousTrack() async throws {
        previousTrackCalls += 1
        if let transportError { throw transportError }
    }

    func seek(to seconds: TimeInterval) async throws {
        seekCalls += 1
        lastSeek = seconds
        if let transportError { throw transportError }
    }

    func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws {
        favoriteWriteCalls += 1
        lastFavoriteTrackID = trackID
        lastFavoriteValue = favorited
        if let favoriteWriteDelay { try await Task.sleep(for: favoriteWriteDelay) }
        if let favoriteWriteError { throw favoriteWriteError }
        if track?.persistentID == trackID {
            track?.isFavorited = favorited
        }
    }
}
