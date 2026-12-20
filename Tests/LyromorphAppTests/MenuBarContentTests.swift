import XCTest
import AppKit
import SwiftUI
@testable import Lyromorph
import LyromorphCore
import LyromorphVisuals

@MainActor
final class MenuBarContentTests: XCTestCase {
    private final class MockUpdateProtocol: URLProtocol, @unchecked Sendable {
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            let response = HTTPURLResponse(
                url: UpdateChecker.latestReleaseEndpoint,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            let body = Data(#"{"tag_name":"v1.0.0","html_url":"https://github.com/Atrey-Vashishth/Lyromorph/releases/tag/v1.0.0"}"#.utf8)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        }
        override func stopLoading() {}
    }

    func testEveryMenuActionMutatesSharedModelStateAndMatchesPlayerBehavior() async throws {
        _ = NSApplication.shared
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockUpdateProtocol.self]
        let checker = UpdateChecker(currentVersion: "1.0.0", session: URLSession(configuration: config))

        let defaults = UserDefaults(suiteName: "LyromorphMenuActionsTests")!
        defaults.removePersistentDomain(forName: "LyromorphMenuActionsTests")
        let legacy = UserDefaults(suiteName: "LuminaMenuActionsTests")!
        legacy.removePersistentDomain(forName: "LuminaMenuActionsTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory),
            updateChecker: checker
        )
        defer { model.controlWindow.window?.close() }

        var settingsOpened = 0
        var openedBugURL: URL?
        var quitCalls = 0

        let actions = MenuBarActions(
            model: model,
            openSettings: { settingsOpened += 1 },
            openURL: { openedBugURL = $0 },
            quit: { quitCalls += 1 }
        )

        actions.openLyromorph()
        XCTAssertTrue(model.controlWindow.isHostingPlayer)
        XCTAssertEqual(model.controlWindow.window?.isVisible, true)

        actions.selectTheme(.styleFisheye)
        XCTAssertEqual(model.settings.selectedTheme, .styleFisheye)

        actions.setKeepAwake(true)
        XCTAssertTrue(model.settings.keepAwakeDuringPlayback)
        actions.setKeepAwake(false)
        XCTAssertFalse(model.settings.keepAwakeDuringPlayback)

        actions.setScreensaverPlayerEnabled(false)
        XCTAssertFalse(model.settings.screensaverPlayerEnabled)
        actions.setScreensaverPlayerEnabled(true)
        XCTAssertTrue(model.settings.screensaverPlayerEnabled)

        actions.setNonLockscreenVisibility(false)
        XCTAssertFalse(model.settings.nonLockscreenVisibility)
        actions.setNonLockscreenVisibility(true)
        XCTAssertTrue(model.settings.nonLockscreenVisibility)

        for choice in LyricFontChoice.allCases {
            actions.selectFont(choice)
            XCTAssertEqual(model.settings.typography.font, choice)
        }

        actions.setTextScale(1.35)
        XCTAssertEqual(model.settings.typography.textScale, 1.35, accuracy: 0.000_1)
        actions.resetTextScale()
        XCTAssertEqual(model.settings.typography.textScale, 1.0, accuracy: 0.000_1)

        let lyricOverride = LyromorphCore.RGBColor(red: 1, green: 0.9, blue: 0.8)
        let highlightOverride = LyromorphCore.RGBColor(red: 0.2, green: 0.9, blue: 0.4)
        let secondaryOverride = LyromorphCore.RGBColor(red: 0.5, green: 0.6, blue: 1)
        actions.setAutoSyncColors(false)
        actions.setLyricTextOverride(lyricOverride)
        actions.setHighlightOverride(highlightOverride)
        actions.setSecondaryTextOverride(secondaryOverride)
        XCTAssertFalse(model.settings.autoSyncColors)
        XCTAssertEqual(model.settings.lyricTextOverride, lyricOverride)
        XCTAssertEqual(model.settings.highlightOverride, highlightOverride)
        XCTAssertEqual(model.settings.secondaryTextOverride, secondaryOverride)

        actions.resetColors()
        XCTAssertTrue(model.settings.autoSyncColors)
        XCTAssertNil(model.settings.lyricTextOverride)
        XCTAssertNil(model.settings.highlightOverride)
        XCTAssertNil(model.settings.secondaryTextOverride)

        actions.checkForUpdates()
        let deadline = ContinuousClock.now + .seconds(2)
        while model.updateCheckResult == nil && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(model.showingUpdateCheck)
        XCTAssertEqual(model.updateCheckResult, .upToDate(current: "1.0.0"))

        actions.showLicense()
        XCTAssertTrue(model.showingLicense)

        actions.openSettingsAction()
        XCTAssertEqual(settingsOpened, 1)

        actions.openPermissionSetup()
        XCTAssertTrue(model.showingOnboarding)

        actions.reportBug()
        XCTAssertEqual(openedBugURL, SupportContact.bugReportURL)

        actions.quitApp()
        XCTAssertEqual(quitCalls, 1)

        XCTAssertEqual(
            MenuBarContentView.screensaverHelpText,
            "Lyromorph screensaver only; not the macOS login window."
        )

        let menuView = MenuBarContentView(model: model)
        XCTAssertNotNil(ImageRenderer(content: menuView.frame(width: 320, height: 640)).cgImage)
    }
}
