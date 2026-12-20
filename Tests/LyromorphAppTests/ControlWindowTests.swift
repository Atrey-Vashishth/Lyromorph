import XCTest
import AppKit
@testable import Lyromorph

@MainActor
final class ControlWindowTests: XCTestCase {
    func testControlWindowPresentsOnceAndReopensAfterClose() throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphControlWindowTests")!
        defaults.removePersistentDomain(forName: "LyromorphControlWindowTests")
        let legacy = UserDefaults(suiteName: "LuminaControlWindowTests")!
        legacy.removePersistentDomain(forName: "LuminaControlWindowTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        let controller = ControlWindowController(model: model)
        defer { controller.window?.close() }

        controller.show()
        let first = try XCTUnwrap(controller.window)
        XCTAssertTrue(first.isVisible)
        XCTAssertTrue(controller.isHostingPlayer)
        XCTAssertTrue(first.styleMask.contains(.titled))
        XCTAssertTrue(first.styleMask.contains(.closable))
        XCTAssertTrue(first.styleMask.contains(.resizable))
        XCTAssertGreaterThanOrEqual(first.contentMinSize.width, 340)
        XCTAssertGreaterThanOrEqual(first.contentMinSize.height, 500)

        controller.show()
        XCTAssertIdentical(controller.window, first)
        XCTAssertEqual(NSApp.windows.filter { $0.delegate === controller }.count, 1)

        first.close()
        XCTAssertNil(controller.window)
        model.presentControlWindow()
        let reopened = try XCTUnwrap(model.controlWindow.window)
        XCTAssertTrue(reopened.isVisible)
    }

    func testAuxiliaryPresentationsUseSingleControlWindow() throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphPresentationTests")!
        defaults.removePersistentDomain(forName: "LyromorphPresentationTests")
        let legacy = UserDefaults(suiteName: "LuminaPresentationTests")!
        legacy.removePersistentDomain(forName: "LuminaPresentationTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        let controller = ControlWindowController(model: model)
        defer { controller.window?.close() }
        controller.show()
        let window = try XCTUnwrap(controller.window)

        model.presentOnboarding()
        XCTAssertIdentical(controller.window, window)
        model.showingOnboarding = false
        model.presentGlowSettings()

        XCTAssertIdentical(controller.window, window)
        XCTAssertTrue(model.showingGlowSettings)
        XCTAssertEqual(NSApp.windows.filter { $0 === window }.count, 1)

        model.showingGlowSettings = false
        model.presentLicense()
        XCTAssertTrue(model.showingLicense)
        XCTAssertIdentical(controller.window, window)
    }

    func testPresentingLicenseOrUpdateCheckClearsConflictingSheetFlags() {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphSheetExclusionTests")!
        defaults.removePersistentDomain(forName: "LyromorphSheetExclusionTests")
        let legacy = UserDefaults(suiteName: "LuminaSheetExclusionTests")!
        legacy.removePersistentDomain(forName: "LuminaSheetExclusionTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.controlWindow.window?.close() }

        model.presentOnboarding()
        XCTAssertTrue(model.showingOnboarding)

        model.presentLicense()
        XCTAssertFalse(model.showingOnboarding)
        XCTAssertTrue(model.showingLicense)
        XCTAssertFalse(model.showingUpdateCheck)

        model.presentOnboarding()
        XCTAssertTrue(model.showingOnboarding)
        XCTAssertFalse(model.showingLicense)
        XCTAssertFalse(model.showingUpdateCheck)
    }
}
