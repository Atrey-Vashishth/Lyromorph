import XCTest
import AppKit
import CoreGraphics
@testable import Lyromorph
import LyromorphCore

@MainActor
final class DisplayOrchestratorTests: XCTestCase {
    func testLaunchDedicatedDisplayCreatesOnscreenWindow() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphDisplayTests")!
        defaults.removePersistentDomain(forName: "LyromorphDisplayTests")
        let legacy = UserDefaults(suiteName: "LuminaDisplayTests")!
        legacy.removePersistentDomain(forName: "LuminaDisplayTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.hideDedicated() }

        model.showDedicated(.single)
        try await Task.sleep(for: .milliseconds(500))

        let expectedFrame = NSScreen.main?.frame ?? NSScreen.screens[0].frame
        let dedicatedWindow = NSApp.windows.first { window in
            window.isVisible && window.styleMask == [.borderless] && window.level == .floating && window.frame == expectedFrame
        }
        XCTAssertNotNil(dedicatedWindow, "Launch Dedicated Display must create the borderless floating screen-sized window")
    }

    func testDedicatedDisplayCanBecomeKeyForInteractiveControls() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphDisplayFocusTests")!
        defaults.removePersistentDomain(forName: "LyromorphDisplayFocusTests")
        let legacy = UserDefaults(suiteName: "LuminaDisplayFocusTests")!
        legacy.removePersistentDomain(forName: "LuminaDisplayFocusTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.hideDedicated() }

        model.showDedicated(.single)

        let window = try XCTUnwrap(NSApp.windows.first {
            $0.isVisible && $0.styleMask == [.borderless] && $0.level == .floating
        })
        XCTAssertTrue(window.canBecomeKey, "Theme and display controls need key-window focus to stay open")
    }

    func testNonLockscreenVisibilityHidesAndRestoresOnlyInSessionDedicatedState() throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphVisibilityTests")!
        defaults.removePersistentDomain(forName: "LyromorphVisibilityTests")
        let legacy = UserDefaults(suiteName: "LuminaVisibilityTests")!
        legacy.removePersistentDomain(forName: "LuminaVisibilityTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.hideDedicated() }

        // Fresh launch never auto-opens dedicated displays
        XCTAssertEqual(model.lifecycle, .menuBarIdle)
        XCTAssertTrue(model.settings.nonLockscreenVisibility)

        // Toggling off then on while idle does NOT launch dedicated windows
        model.settings.nonLockscreenVisibility = false
        model.settings.nonLockscreenVisibility = true
        XCTAssertEqual(model.lifecycle, .menuBarIdle)

        // Active dedicated display hides when Non-lockscreen Visibility turns off
        model.showDedicated(.single)
        XCTAssertNotEqual(model.lifecycle, .menuBarIdle)

        model.settings.nonLockscreenVisibility = false
        XCTAssertEqual(model.lifecycle, .menuBarIdle)

        // Attempting to open while hidden stays hidden
        model.showDedicated(.single)
        XCTAssertEqual(model.lifecycle, .menuBarIdle)

        // Re-enabling restores the in-session dedicated state once
        model.settings.nonLockscreenVisibility = true
        XCTAssertNotEqual(model.lifecycle, .menuBarIdle)
    }

    func testPerDisplaySelectionAndMirroringPreserveIndependentAssignments() throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphPerDisplayTests")!
        defaults.removePersistentDomain(forName: "LyromorphPerDisplayTests")
        let legacy = UserDefaults(suiteName: "LuminaPerDisplayTests")!
        legacy.removePersistentDomain(forName: "LuminaPerDisplayTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        let d1 = DisplayDescriptor(id: "d1", name: "Built-in", isMain: true, isBuiltIn: true, frameWidth: 1_512, frameHeight: 982)
        let d2 = DisplayDescriptor(id: "d2", name: "External", isMain: false, isBuiltIn: false, frameWidth: 2_560, frameHeight: 1_440)
        model.displays.displayProvider = { [d1, d2] }

        let initialTheme = model.settings.selectedTheme
        let initialBackground = model.settings.backgroundMode

        // Editing a secondary display in independent mode must NOT overwrite global settings
        model.setDisplayTheme(.styleGlide, for: "d2")
        model.setDisplayBackground(.pureBlack, for: "d2")
        XCTAssertEqual(model.settings.selectedTheme, initialTheme)
        XCTAssertEqual(model.settings.backgroundMode, initialBackground)

        // Editing the main display DOES sync global settings
        model.setDisplayTheme(.styleEcho, for: "d1")
        model.setDisplayBackground(.fullBleedArtwork, for: "d1")
        XCTAssertEqual(model.settings.selectedTheme, .styleEcho)
        XCTAssertEqual(model.settings.backgroundMode, .fullBleedArtwork)

        model.setDisplayEnabled(true, for: "d2")
        model.setDisplayMirrored(true)
        // Editing while mirrored syncs global settings and updates mirroredAssignment only
        model.setDisplayTheme(.styleShip, for: "d2")
        model.setDisplayBackground(.fluidArtworkMask, for: "d2")
        XCTAssertEqual(model.settings.selectedTheme, .styleShip)
        XCTAssertEqual(model.settings.backgroundMode, .fluidArtworkMask)
        XCTAssertEqual(model.resolvedDisplayConfiguration().mirroredAssignment.theme, .styleShip)
        XCTAssertEqual(model.resolvedDisplayConfiguration().independentAssignments["d2"]?.theme, .styleGlide)

        model.setDisplayMirrored(false)
        XCTAssertEqual(model.resolvedDisplayConfiguration().independentAssignments["d2"]?.theme, .styleGlide)
        XCTAssertEqual(model.resolvedDisplayConfiguration().independentAssignments["d2"]?.backgroundMode, .pureBlack)
    }

    func testScreenChangeDuringScreensaverPreservesPreviousDedicatedState() throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphScreensaverRebuildTests")!
        defaults.removePersistentDomain(forName: "LyromorphScreensaverRebuildTests")
        let legacy = UserDefaults(suiteName: "LuminaScreensaverRebuildTests")!
        legacy.removePersistentDomain(forName: "LuminaScreensaverRebuildTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.hideDedicated() }

        model.showDedicated(.single)
        XCTAssertEqual(model.lifecycle, .dedicatedSingle)

        model.displays.activateScreensaver()
        XCTAssertEqual(model.lifecycle, .screensaverActive)

        model.displays.rebuildForScreenChange()
        XCTAssertEqual(model.lifecycle, .screensaverActive)

        model.displays.dismissScreensaver()
        XCTAssertEqual(model.lifecycle, .dedicatedSingle)
    }
}
