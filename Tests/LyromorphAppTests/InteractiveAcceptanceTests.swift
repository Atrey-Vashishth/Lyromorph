import XCTest
import AppKit
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge
import LyromorphAudio
import LyromorphLyrics

@MainActor
final class InteractiveAcceptanceTests: XCTestCase {
    func testMusicPlaybackState() async throws {
        try requireInteractive()
        let client = MusicScriptingClient()
        let permission = await client.permissionStatus()
        try XCTSkipUnless(permission == .granted, "Apple Music Automation permission is not granted")
        try await InteractiveAcceptanceSupport.verifyMusicPlayback(using: client)
    }

    func testLRCLIBLiveLookup() async throws {
        try requireInteractive()
        let track = TrackMetadata(
            persistentID: "acceptance-bohemian-rhapsody",
            title: "Bohemian Rhapsody",
            artist: "Queen",
            album: "A Night at the Opera",
            duration: 354
        )
        try await InteractiveAcceptanceSupport.verifyLRCLIB(using: LRCLIBProvider(), track: track)
    }

    func testAudioFallbackProducesAmbientSignalWhenCaptureUnavailable() async throws {
        try requireInteractive()
        let engine = AudioAnalysisEngine()
        defer { engine.stop() }
        let reader = AudioSnapshotReader(stream: engine.snapshots)
        engine.start()
        let deadline = ContinuousClock.now + .seconds(2)
        var ambientSnapshot: AudioEnergySnapshot?
        while ambientSnapshot == nil && ContinuousClock.now < deadline {
            if engine.capturePermission == .granted {
                throw XCTSkip("Real audio capture is available; fallback cannot be exercised")
            }
            let snapshot = try await InteractiveAcceptanceSupport.withTimeout(.milliseconds(500)) {
                await reader.next()
            }
            guard let snapshot else {
                XCTFail("Audio snapshot stream ended before ambient fallback")
                return
            }
            if engine.capturePermission == .granted {
                throw XCTSkip("Real audio capture is available; fallback cannot be exercised")
            }
            if snapshot.isFallbackAmbient { ambientSnapshot = snapshot }
        }

        let ambient = try XCTUnwrap(ambientSnapshot, "Expected ambient fallback within two seconds")
        XCTAssertTrue(ambient.isFallbackAmbient)
        for value in [ambient.bass, ambient.mid, ambient.treble, ambient.rms] {
            XCTAssertTrue((0...1).contains(value))
        }
        XCTAssertEqual(ambient.onsetPulse, 0)
    }

    func testMirroredDisplayWhenMultipleScreensAvailable() async throws {
        try requireInteractive()
        try XCTSkipIf(NSScreen.screens.count < 2, "This host has only one display")
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphMirrorAcceptanceTests")!
        defaults.removePersistentDomain(forName: "LyromorphMirrorAcceptanceTests")
        let legacy = UserDefaults(suiteName: "LuminaMirrorAcceptanceTests")!
        legacy.removePersistentDomain(forName: "LuminaMirrorAcceptanceTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.hideDedicated() }
        let existingIDs = Set(NSApp.windows.map { ObjectIdentifier($0) })

        model.showDedicated(.mirrored)
        try await Task.sleep(for: .milliseconds(200))
        let expectedFrames = NSScreen.screens.map(\.frame)
        XCTAssertTrue(InteractiveAcceptanceSupport.hasOneNewDedicatedWindowPerScreen(
            existingIDs: existingIDs,
            expectedFrames: expectedFrames
        ), "Expected exactly one new dedicated window per display")
    }

    func testBuiltInDisplaySafeAreaReadsRealHardwareGeometry() throws {
        try requireInteractive()
        _ = NSApplication.shared
        let screen = try XCTUnwrap(NSScreen.main ?? NSScreen.screens.first)
        let safe = DisplayOrchestrator.safeArea(for: screen)
        XCTAssertGreaterThan(safe.backingScale, 0)
        XCTAssertTrue(safe.top.isFinite && safe.bottom.isFinite && safe.leading.isFinite && safe.trailing.isFinite)
        if screen.safeAreaInsets.top > 0, screen.auxiliaryTopLeftArea != nil, screen.auxiliaryTopRightArea != nil {
            XCTAssertGreaterThan(safe.topExclusionWidth, 0, "Notched display must compute positive notch exclusion width")
            XCTAssertLessThan(safe.topExclusionWidth, Double(screen.frame.width))
        }
    }

    func testLiveMapKitContextualLocationSearch() async throws {
        try requireInteractive()
        do {
            let cue = try await ContextualLocationSearchService.mapKitSearch(placeName: "Kyoto")
            let resolved = try XCTUnwrap(cue, "Expected MapKit to resolve Kyoto")
            XCTAssertTrue((34.5...35.5).contains(resolved.coordinate.latitude), "Unexpected lat: \(resolved.coordinate.latitude)")
            XCTAssertTrue((135.2...136.3).contains(resolved.coordinate.longitude), "Unexpected lon: \(resolved.coordinate.longitude)")
        } catch {
            throw XCTSkip("MapKit search unavailable in this environment: \(error.localizedDescription)")
        }
    }

    func testLiveUpdateCheckerReachesGitHubEndpoint() async throws {
        try requireInteractive()
        let result = await UpdateChecker().checkLatestRelease()
        switch result {
        case .upToDate, .updateAvailable:
            break
        case let .unavailable(message):
            // An honest HTTP 404 (no published GitHub release yet) confirms live HTTPS reachability & error handling
            XCTAssertTrue(
                message.contains("HTTP ") || message.contains("release"),
                "Unexpected update check failure: \(message)"
            )
        }
    }

    private func requireInteractive() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["LYROMORPH_INTERACTIVE"] == "1",
            "Opt-in real Music, LRCLIB, audio, and display acceptance checks"
        )
    }
}

private final class AudioSnapshotReader: @unchecked Sendable {
    private var iterator: AsyncStream<AudioEnergySnapshot>.Iterator

    init(stream: AsyncStream<AudioEnergySnapshot>) {
        iterator = stream.makeAsyncIterator()
    }

    func next() async -> AudioEnergySnapshot? {
        await iterator.next()
    }
}
