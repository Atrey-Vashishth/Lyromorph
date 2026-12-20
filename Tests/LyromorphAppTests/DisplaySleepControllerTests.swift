import XCTest
import AppKit
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge

@MainActor
final class DisplaySleepControllerTests: XCTestCase {
    func testPlayingWithHiddenWindowsAndKeepAwakeCreatesAndReleasesOnce() {
        var createdReasons: [String] = []
        var releasedIDs: [UInt32] = []
        var nextID: UInt32 = 100

        let controller = DisplaySleepController(
            createAssertion: { reason in
                createdReasons.append(reason)
                nextID += 1
                return nextID
            },
            releaseAssertion: { id in
                releasedIDs.append(id)
            }
        )

        controller.update(isPlaying: true, keepAwake: true, screensaverVisible: false)
        XCTAssertEqual(createdReasons.count, 1)
        XCTAssertTrue(releasedIDs.isEmpty)

        // Repeated updates while already active must not create duplicates
        controller.update(isPlaying: true, keepAwake: true, screensaverVisible: false)
        controller.update(isPlaying: true, keepAwake: true, screensaverVisible: true)
        XCTAssertEqual(createdReasons.count, 1)
        XCTAssertTrue(releasedIDs.isEmpty)

        // Pausing releases exactly once
        controller.update(isPlaying: false, keepAwake: true, screensaverVisible: false)
        XCTAssertEqual(releasedIDs, [101])

        // Repeated paused updates do not release again
        controller.update(isPlaying: false, keepAwake: true, screensaverVisible: false)
        XCTAssertEqual(releasedIDs, [101])
    }

    func testDisablingKeepAwakeReleasesUnlessScreensaverIsVisible() {
        var createdCount = 0
        var releasedIDs: [UInt32] = []
        var nextID: UInt32 = 10

        let controller = DisplaySleepController(
            createAssertion: { _ in
                createdCount += 1
                nextID += 1
                return nextID
            },
            releaseAssertion: { releasedIDs.append($0) }
        )

        controller.update(isPlaying: true, keepAwake: true, screensaverVisible: false)
        XCTAssertEqual(createdCount, 1)

        controller.update(isPlaying: true, keepAwake: false, screensaverVisible: false)
        XCTAssertEqual(releasedIDs, [11])

        // Visible screensaver while playing still holds assertion even with keepAwake disabled
        controller.update(isPlaying: true, keepAwake: false, screensaverVisible: true)
        XCTAssertEqual(createdCount, 2)
        XCTAssertEqual(releasedIDs, [11])

        // Stop is idempotent
        controller.stop()
        controller.stop()
        XCTAssertEqual(releasedIDs, [11, 12])
    }

    func testScreensaverPlayerEnabledUsesSelectedThemeWithoutForcingAnotherStyle() throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphScreensaverRoutingTests")!
        defaults.removePersistentDomain(forName: "LyromorphScreensaverRoutingTests")
        let legacy = UserDefaults(suiteName: "LuminaScreensaverRoutingTests")!
        legacy.removePersistentDomain(forName: "LuminaScreensaverRoutingTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        model.settings.selectedTheme = .styleGlide
        model.settings.screensaverPlayerEnabled = true
        model.settings.showsClock = true

        XCTAssertFalse(ScreensaverPolicy.shouldPresentClockOnly(
            isScreensaver: true,
            isPlaying: true,
            playerEnabled: model.settings.screensaverPlayerEnabled,
            showsClock: model.settings.showsClock
        ))
        XCTAssertEqual(model.settings.selectedTheme, .styleGlide)
    }

    func testAppModelUpdatesSleepAssertionOnHiddenPlaybackToggleAndStop() async throws {
        _ = NSApplication.shared
        var created = 0
        var released = 0
        let sleepController = DisplaySleepController(
            createAssertion: { _ in
                created += 1
                return UInt32(created)
            },
            releaseAssertion: { _ in
                released += 1
            }
        )
        let scripting = PermissionScripting()
        await scripting.setTrack(TrackMetadata(
            persistentID: "sleep-track",
            title: "Wake Track",
            artist: "Artist",
            album: "Album",
            duration: 180
        ))
        _ = await scripting.requestPermission()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let defaults = UserDefaults(suiteName: "LyromorphSleepModelTests")!
        defaults.removePersistentDomain(forName: "LyromorphSleepModelTests")
        let legacy = UserDefaults(suiteName: "LuminaSleepModelTests")!
        legacy.removePersistentDomain(forName: "LuminaSleepModelTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory),
            displaySleep: sleepController
        )
        defer { model.controlWindow.window?.close() }

        await model.start()
        let deadline = ContinuousClock.now + .seconds(2)
        while !model.isPlaying && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(model.isPlaying)
        XCTAssertFalse(model.isVisible)
        XCTAssertEqual(created, 0)

        model.settings.keepAwakeDuringPlayback = true
        XCTAssertEqual(created, 1)
        XCTAssertEqual(released, 0)

        model.settings.keepAwakeDuringPlayback = false
        XCTAssertEqual(released, 1)

        model.settings.keepAwakeDuringPlayback = true
        XCTAssertEqual(created, 2)
        await model.stop()
        XCTAssertEqual(released, 2)
    }

    func testTerminationNotificationReleasesAssertionAndEmptyScreensaverDoesNotActivate() async throws {
        _ = NSApplication.shared
        var created = 0
        var released = 0
        let sleepController = DisplaySleepController(
            createAssertion: { _ in
                created += 1
                return UInt32(created)
            },
            releaseAssertion: { _ in
                released += 1
            }
        )
        let scripting = PermissionScripting()
        await scripting.setTrack(TrackMetadata(
            persistentID: "term-track",
            title: "Term Track",
            artist: "Artist",
            album: "Album",
            duration: 180
        ))
        _ = await scripting.requestPermission()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let defaults = UserDefaults(suiteName: "LyromorphTermSleepTests")!
        defaults.removePersistentDomain(forName: "LyromorphTermSleepTests")
        let legacy = UserDefaults(suiteName: "LuminaTermSleepTests")!
        legacy.removePersistentDomain(forName: "LuminaTermSleepTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory),
            displaySleep: sleepController
        )
        defer { model.controlWindow.window?.close() }

        model.settings.screensaverPlayerEnabled = false
        model.settings.showsClock = false
        model.activateScreensaver()
        XCTAssertEqual(model.lifecycle, .menuBarIdle)

        await model.start()
        let deadline = ContinuousClock.now + .seconds(2)
        while !model.isPlaying && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        model.settings.keepAwakeDuringPlayback = true
        XCTAssertEqual(created, 1)
        XCTAssertEqual(released, 0)

        NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: NSApp)
        XCTAssertEqual(released, 1)

        await model.stop()
        XCTAssertEqual(released, 1)
    }
}
