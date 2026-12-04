import XCTest
import AppKit
@testable import Lyromorph

@MainActor
final class InteractiveAccessibilityTests: XCTestCase {
    func testControlWindowKeyboardTraversal() async throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["LYROMORPH_INTERACTIVE"] == "1",
            "Opt-in keyboard integration check; no Accessibility permission is required"
        )
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.regular)
        NSRunningApplication.current.activate(options: [.activateAllWindows])
        let defaults = UserDefaults(suiteName: "LyromorphKeyboardTests")!
        defaults.removePersistentDomain(forName: "LyromorphKeyboardTests")
        let legacy = UserDefaults(suiteName: "LuminaKeyboardTests")!
        legacy.removePersistentDomain(forName: "LuminaKeyboardTests")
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
        window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .milliseconds(100))
        try XCTSkipIf(!NSApp.isActive || !window.isKeyWindow, "Test host cannot activate a key control window for keyboard traversal")
        let initialResponder = window.firstResponder

        let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "\t",
            charactersIgnoringModifiers: "\t",
            isARepeat: false,
            keyCode: 48
        )
        let keyEvent = try XCTUnwrap(event)
        NSApp.sendEvent(keyEvent)
        try await Task.sleep(for: .milliseconds(100))

        XCTAssertNotEqual(window.firstResponder, initialResponder, "Tab must move keyboard focus to another control")
        XCTAssertFalse(window.firstResponder === window, "Focus must leave the window itself")
        XCTAssertTrue(window.firstResponder is NSView, "Focus must reach a view control")
    }
}
