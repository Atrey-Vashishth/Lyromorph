import XCTest
import AppKit
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge
import LyromorphLyrics

@MainActor
final class AcceptanceSupportTests: XCTestCase {
    func testStoppedMusicIsValidAndNotRunningSkips() async throws {
        let stopped = AcceptanceMusicScripting(state: .stopped, track: Self.track)
        try await InteractiveAcceptanceSupport.verifyMusicPlayback(using: stopped)

        let notRunning = AcceptanceMusicScripting(stateError: MusicBridgeError.musicNotRunning)
        await assertSkip { try await InteractiveAcceptanceSupport.verifyMusicPlayback(using: notRunning) }
    }

    func testLRCLIBOnlyNetworkFailuresAndNoResultsSkip() async {
        let malformed = AcceptanceLyricsProvider(error: DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "malformed")))
        do {
            _ = try await InteractiveAcceptanceSupport.verifyLRCLIB(using: malformed, track: Self.track)
            XCTFail("Malformed responses must fail")
        } catch {
            XCTAssertTrue(error is DecodingError, "Unexpected error: \(error)")
        }

        let cancelled = AcceptanceLyricsProvider(error: CancellationError())
        do {
            _ = try await InteractiveAcceptanceSupport.verifyLRCLIB(using: cancelled, track: Self.track)
            XCTFail("Cancellation must propagate")
        } catch {
            XCTAssertTrue(error is CancellationError, "Unexpected error: \(error)")
        }

        let offline = AcceptanceLyricsProvider(error: URLError(.notConnectedToInternet))
        await assertSkip { try await InteractiveAcceptanceSupport.verifyLRCLIB(using: offline, track: Self.track) }
        let noResults = AcceptanceLyricsProvider()
        await assertSkip { try await InteractiveAcceptanceSupport.verifyLRCLIB(using: noResults, track: Self.track) }
    }

    func testMirroredSelectionRequiresOneNewWindowPerFrame() {
        let frames = [
            CGRect(x: 0, y: 0, width: 800, height: 600),
            CGRect(x: 800, y: 0, width: 800, height: 600)
        ]
        let existing = Self.dedicatedWindow(frame: frames[0])
        defer { existing.close() }
        let existingIDs = Set([ObjectIdentifier(existing)])
        XCTAssertFalse(InteractiveAcceptanceSupport.hasOneNewDedicatedWindowPerScreen(
            existingIDs: existingIDs,
            expectedFrames: frames,
            candidates: [existing]
        ))

        let first = Self.dedicatedWindow(frame: frames[0])
        let second = Self.dedicatedWindow(frame: frames[1])
        defer { first.close(); second.close() }
        XCTAssertTrue(InteractiveAcceptanceSupport.hasOneNewDedicatedWindowPerScreen(
            existingIDs: existingIDs,
            expectedFrames: frames,
            candidates: [existing, first, second]
        ))

        let duplicate = Self.dedicatedWindow(frame: frames[0])
        defer { duplicate.close() }
        XCTAssertFalse(InteractiveAcceptanceSupport.hasOneNewDedicatedWindowPerScreen(
            existingIDs: existingIDs,
            expectedFrames: frames,
            candidates: [existing, first, second, duplicate]
        ))
    }

    func testTimeoutInterruptsStalledRead() async {
        do {
            _ = try await InteractiveAcceptanceSupport.withTimeout(.milliseconds(20)) { () async throws -> Bool? in
                try? await Task.sleep(for: .seconds(30))
                return true
            }
            XCTFail("A stalled read must time out")
        } catch {
            XCTAssertTrue(error is InteractiveAcceptanceSupport.TimeoutError, "Unexpected error: \(error)")
        }
    }

    private static let track = TrackMetadata(
        persistentID: "acceptance-fixture",
        title: "Bohemian Rhapsody",
        artist: "Queen",
        album: "A Night at the Opera",
        duration: 354
    )

    private static func dedicatedWindow(frame: CGRect) -> NSWindow {
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.orderFrontRegardless()
        return window
    }

    private func assertSkip(_ operation: () async throws -> Void) async {
        do {
            try await operation()
            XCTFail("Expected environmental skip")
        } catch {
            XCTAssertTrue(error is XCTSkip, "Expected XCTSkip, got \(error)")
        }
    }
}

private actor AcceptanceMusicScripting: MusicScripting {
    let state: PlaybackState
    let stateError: Error?
    let track: TrackMetadata?

    init(state: PlaybackState = .playing, stateError: Error? = nil, track: TrackMetadata? = nil) {
        self.state = state
        self.stateError = stateError
        self.track = track
    }

    func playerPosition() async throws -> TimeInterval { 0 }
    func playerState() async throws -> PlaybackState {
        if let stateError { throw stateError }
        return state
    }
    func currentTrack() async throws -> TrackMetadata? { track }
    func artworkData() async throws -> Data? { nil }
    func permissionStatus() async -> PermissionStatus { .granted }
    func requestPermission() async -> PermissionStatus { .granted }
    func playPause() async throws {}
    func nextTrack() async throws {}
    func previousTrack() async throws {}
    func seek(to seconds: TimeInterval) async throws {}
}

private actor AcceptanceLyricsProvider: LyricsProvider {
    let id = "acceptance"
    let priority = 100
    let result: TimedTrackLyrics?
    let error: Error?

    init(result: TimedTrackLyrics? = nil, error: Error? = nil) {
        self.result = result
        self.error = error
    }

    func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics? {
        if let error { throw error }
        return result
    }
}
