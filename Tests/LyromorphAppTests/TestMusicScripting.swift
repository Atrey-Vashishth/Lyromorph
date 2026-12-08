import Foundation
import LyromorphCore
import LyromorphMusicBridge

actor PermissionScripting: MusicScripting {
    private(set) var currentTrackCalls = 0
    private(set) var positionCalls = 0
    private(set) var seekCalls = 0
    private(set) var lastSeek: TimeInterval?
    private var status: PermissionStatus = .notDetermined
    private var transportError: Error?
    private var permissionDelay: Duration?

    func setTransportError(_ error: Error?) { transportError = error }
    func setPermissionDelay(_ delay: Duration?) { permissionDelay = delay }

    func playerPosition() async throws -> TimeInterval {
        positionCalls += 1
        return 0
    }

    func playerState() async throws -> PlaybackState { .playing }

    func currentTrack() async throws -> TrackMetadata? {
        currentTrackCalls += 1
        return nil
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
        if let transportError { throw transportError }
    }

    func nextTrack() async throws {
        if let transportError { throw transportError }
    }

    func previousTrack() async throws {
        if let transportError { throw transportError }
    }

    func seek(to seconds: TimeInterval) async throws {
        seekCalls += 1
        lastSeek = seconds
        if let transportError { throw transportError }
    }
}
