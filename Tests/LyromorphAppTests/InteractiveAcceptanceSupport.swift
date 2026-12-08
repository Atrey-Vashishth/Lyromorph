import XCTest
import AppKit
import LyromorphCore
import LyromorphMusicBridge
import LyromorphLyrics

enum InteractiveAcceptanceSupport {
    struct TimeoutError: Error {}

    static func verifyMusicPlayback(using client: any MusicScripting) async throws {
        do {
            _ = try await client.playerState()
            let track = try await client.currentTrack()
            try XCTSkipIf(track == nil, "Music.app has no current track")
            XCTAssertFalse(track?.persistentID.isEmpty == true)
            XCTAssertGreaterThan(track?.duration ?? 0, 0)
        } catch MusicBridgeError.musicNotRunning {
            throw XCTSkip("Music.app is not running")
        }
    }

    static func verifyLRCLIB(using provider: any LyricsProvider, track: TrackMetadata) async throws {
        do {
            let lyrics = try await provider.lyrics(for: track)
            try XCTSkipIf(lyrics == nil, "LRCLIB returned no matching lyrics for this track")
            if lyrics?.quality == .instrumental { return }
            XCTAssertFalse(lyrics?.lines.isEmpty == true)
            XCTAssertTrue(lyrics?.lines.allSatisfy { $0.isValid } == true)
        } catch let error as URLError {
            throw XCTSkip("LRCLIB network unavailable: \(error.localizedDescription)")
        }
    }

    @MainActor
    static func hasOneNewDedicatedWindowPerScreen(
        existingIDs: Set<ObjectIdentifier>,
        expectedFrames: [CGRect],
        candidates: [NSWindow]? = nil
    ) -> Bool {
        let windows = (candidates ?? NSApp.windows).filter { window in
            !existingIDs.contains(ObjectIdentifier(window)) &&
                window.isVisible &&
                window.styleMask == [.borderless] &&
                window.level == .floating &&
                expectedFrames.contains(window.frame)
        }
        return windows.count == expectedFrames.count && expectedFrames.allSatisfy { frame in
            windows.count(where: { $0.frame == frame }) == 1
        }
    }

    static func withTimeout<T: Sendable>(
        _ duration: Duration,
        operation: @escaping @Sendable () async throws -> T?
    ) async throws -> T? {
        try await withThrowingTaskGroup(of: T?.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(for: duration)
                throw TimeoutError()
            }
            defer { group.cancelAll() }
            return try await group.next() ?? nil
        }
    }
}
