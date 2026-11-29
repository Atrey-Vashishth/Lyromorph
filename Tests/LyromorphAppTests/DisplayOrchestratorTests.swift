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
        let model = AppModel(defaults: defaults)
        defer { model.hideDedicated() }

        model.showDedicated(.single)
        try await Task.sleep(for: .milliseconds(500))

        let windows = try XCTUnwrap(CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]])
        let processID = getpid()
        let largeWindows = windows.filter { window in
            guard let owner = window["kCGWindowOwnerPID"] as? Int, owner == processID,
                  let bounds = window["kCGWindowBounds"] as? [String: CGFloat],
                  let width = bounds["Width"], let height = bounds["Height"] else { return false }
            return width > 100 && height > 100
        }
        XCTAssertFalse(largeWindows.isEmpty, "Launch Dedicated Display must create an onscreen full-screen window")
    }

    func testDedicatedDisplayCanBecomeKeyForInteractiveControls() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphDisplayFocusTests")!
        defaults.removePersistentDomain(forName: "LyromorphDisplayFocusTests")
        let model = AppModel(defaults: defaults)
        defer { model.hideDedicated() }

        model.showDedicated(.single)

        let window = try XCTUnwrap(NSApp.windows.first {
            $0.isVisible && $0.styleMask == [.borderless] && $0.level == .floating
        })
        XCTAssertTrue(window.canBecomeKey, "Theme and display controls need key-window focus to stay open")
    }
}
