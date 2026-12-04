import XCTest
import AppKit
@testable import Lyromorph
import LyromorphCore
import LyromorphVisuals
import LyromorphMusicBridge

@MainActor
final class TransportIntegrationTests: XCTestCase {
    func testScrubCompletionReachesMusicScripting() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphTransportIntegrationTests")!
        defaults.removePersistentDomain(forName: "LyromorphTransportIntegrationTests")
        let legacy = UserDefaults(suiteName: "LuminaTransportIntegrationTests")!
        legacy.removePersistentDomain(forName: "LuminaTransportIntegrationTests")
        let scripting = PermissionScripting()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )

        var scrubbing = PlaybackScrubbing()
        scrubbing.update(42)
        completeScrubbing(&scrubbing) { model.transportActions().seek($0) }
        let deadline = ContinuousClock.now + .seconds(2)
        while await scripting.seekCalls == 0 && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        let lastSeek = await scripting.lastSeek
        let seekCalls = await scripting.seekCalls
        XCTAssertEqual(lastSeek, 42)
        XCTAssertEqual(seekCalls, 1)
        await coordinator.stop()
    }

    func testSeekFailureSurfacesTransportError() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphSeekFailureTests")!
        defaults.removePersistentDomain(forName: "LyromorphSeekFailureTests")
        let legacy = UserDefaults(suiteName: "LuminaSeekFailureTests")!
        legacy.removePersistentDomain(forName: "LuminaSeekFailureTests")
        let scripting = PermissionScripting()
        await scripting.setTransportError(TransportTestError.expected)
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )

        model.transportActions().seek(42)
        let deadline = ContinuousClock.now + .seconds(2)
        while model.connectionTestStatus.isEmpty && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        let seekCalls = await scripting.seekCalls
        let lastSeek = await scripting.lastSeek
        XCTAssertEqual(seekCalls, 1)
        XCTAssertEqual(lastSeek, 42)
        XCTAssertEqual(model.connectionTestStatus, "Playback control failed. Check Music.app automation permission.")
        await coordinator.stop()
    }
}

private enum TransportTestError: Error {
    case expected
}
