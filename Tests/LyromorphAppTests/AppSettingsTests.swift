import XCTest
import AppKit
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge

@MainActor
final class AppSettingsTests: XCTestCase {
    func testStoredSettingsLoadFromCurrentDefaults() throws {
        let suiteName = "LyromorphAppSettingsTests"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let expected = AppSettings(selectedTheme: .messagesMap, showDockIcon: true)
        defaults.set(try JSONEncoder().encode(expected), forKey: "AppSettings.v1")

        let settings = AppModel.loadSettings(defaults: defaults)

        XCTAssertEqual(settings.selectedTheme, .messagesMap)
        XCTAssertTrue(settings.showDockIcon)
    }

    func testCurrentSettingsTakePrecedenceOverLegacy() throws {
        let defaults = UserDefaults(suiteName: "LyromorphCurrentPrecedenceTests")!
        defaults.removePersistentDomain(forName: "LyromorphCurrentPrecedenceTests")
        defer { defaults.removePersistentDomain(forName: "LyromorphCurrentPrecedenceTests") }
        let legacy = UserDefaults(suiteName: "LuminaCurrentPrecedenceTests")!
        legacy.removePersistentDomain(forName: "LuminaCurrentPrecedenceTests")
        defer { legacy.removePersistentDomain(forName: "LuminaCurrentPrecedenceTests") }
        defaults.set(try JSONEncoder().encode(AppSettings(selectedTheme: .messagesMap)), forKey: "AppSettings.v1")
        legacy.set(try JSONEncoder().encode(AppSettings(selectedTheme: .constellation)), forKey: "AppSettings.v1")

        let settings = AppModel.loadSettings(defaults: defaults, legacyDefaults: legacy)

        XCTAssertEqual(settings.selectedTheme, .messagesMap)
    }

    func testLegacyOnboardingSuppressesSetup() throws {
        let defaults = UserDefaults(suiteName: "LyromorphOnboardingTests")!
        defaults.removePersistentDomain(forName: "LyromorphOnboardingTests")
        defer { defaults.removePersistentDomain(forName: "LyromorphOnboardingTests") }
        let legacy = UserDefaults(suiteName: "LuminaOnboardingTests")!
        legacy.removePersistentDomain(forName: "LuminaOnboardingTests")
        defer { legacy.removePersistentDomain(forName: "LuminaOnboardingTests") }
        legacy.set(true, forKey: "hasCompletedOnboarding")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )

        XCTAssertFalse(model.showingOnboarding)
    }

    func testStartupSkipsScriptingRefreshUntilAutomationAllowed() async throws {
        let defaults = UserDefaults(suiteName: "LyromorphPermissionTests")!
        defaults.removePersistentDomain(forName: "LyromorphPermissionTests")
        defer { defaults.removePersistentDomain(forName: "LyromorphPermissionTests") }
        let legacy = UserDefaults(suiteName: "LuminaPermissionTests")!
        legacy.removePersistentDomain(forName: "LuminaPermissionTests")
        defer { legacy.removePersistentDomain(forName: "LuminaPermissionTests") }
        let scripting = PermissionScripting()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacyDirectory = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let model = AppModel(defaults: defaults, legacyDefaults: legacy, musicCoordinator: coordinator, cacheDirectory: directory, legacyCacheDirectory: legacyDirectory)

        _ = NSApplication.shared
        await model.start()
        var refreshCount = await scripting.currentTrackCalls
        XCTAssertEqual(refreshCount, 0)

        await model.requestAutomationPermission()
        refreshCount = await scripting.currentTrackCalls
        XCTAssertEqual(refreshCount, 1)
        await coordinator.stop()
    }

    func testForgedNotificationDoesNotScriptBeforePermission() async throws {
        let scripting = PermissionScripting()
        let center = DistributedNotificationCenter()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: center),
            scripting: scripting
        )
        await coordinator.start()
        center.postNotificationName(
            MusicNotificationObserver.playerInfoNotification,
            object: nil,
            userInfo: [
                "Player State": "Playing",
                "Name": "Forged Track",
                "Artist": "Attacker",
                "Album": "Untrusted",
                "PersistentID": "FORGED-PERMISSION",
                "Total Time": 100_000,
                "Player Position": 12.5
            ]
        )
        try? await Task.sleep(for: .milliseconds(350))

        let positionCalls = await scripting.positionCalls
        let trackCalls = await scripting.currentTrackCalls
        XCTAssertEqual(positionCalls, 0)
        XCTAssertEqual(trackCalls, 0)
        await coordinator.stop()
    }

    func testTransportFailureUpdatesStatus() async throws {
        let defaults = UserDefaults(suiteName: "LyromorphTransportTests")!
        defaults.removePersistentDomain(forName: "LyromorphTransportTests")
        defer { defaults.removePersistentDomain(forName: "LyromorphTransportTests") }
        let legacy = UserDefaults(suiteName: "LuminaTransportTests")!
        legacy.removePersistentDomain(forName: "LuminaTransportTests")
        defer { legacy.removePersistentDomain(forName: "LuminaTransportTests") }
        let scripting = PermissionScripting()
        await scripting.setTransportError(MusicBridgeError.automationDenied)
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

        model.transportActions().playPause()
        try await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(model.connectionTestStatus, "Playback control failed. Check Music.app automation permission.")
        await coordinator.stop()
    }

    func testLegacySettingsMigrateToLyromorph() throws {
        let defaults = UserDefaults(suiteName: "LyromorphMigrationTests")!
        defaults.removePersistentDomain(forName: "LyromorphMigrationTests")
        defer { defaults.removePersistentDomain(forName: "LyromorphMigrationTests") }
        let legacy = UserDefaults(suiteName: "LuminaMigrationTests")!
        legacy.removePersistentDomain(forName: "LuminaMigrationTests")
        defer { legacy.removePersistentDomain(forName: "LuminaMigrationTests") }
        let expected = AppSettings(selectedTheme: .messagesMap, showDockIcon: true)
        legacy.set(try JSONEncoder().encode(expected), forKey: "AppSettings.v1")

        let settings = AppModel.loadSettings(defaults: defaults, legacyDefaults: legacy)

        XCTAssertEqual(settings.selectedTheme, .messagesMap)
        XCTAssertTrue(settings.showDockIcon)
        XCTAssertNotNil(defaults.data(forKey: "AppSettings.v1"))
    }
}

private actor PermissionScripting: MusicScripting {
    private(set) var currentTrackCalls = 0
    private(set) var positionCalls = 0
    private var status: PermissionStatus = .notDetermined
    private var transportError: Error?

    func setTransportError(_ error: Error?) { transportError = error }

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
    func permissionStatus() async -> PermissionStatus { status }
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
    func seek(to seconds: TimeInterval) async throws {}
}
