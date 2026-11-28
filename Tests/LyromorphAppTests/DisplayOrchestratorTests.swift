import XCTest
import AppKit
import CoreGraphics
@testable import Lyromorph
import LuminaCore

@MainActor
final class DisplayOrchestratorTests: XCTestCase {
    func testLaunchDedicatedDisplayCreatesOnscreenWindow() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LuminaDisplayTests")!
        defaults.removePersistentDomain(forName: "LuminaDisplayTests")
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
}
