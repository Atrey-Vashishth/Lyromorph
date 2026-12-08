import XCTest
import AppKit
@testable import Lyromorph
import LyromorphMusicBridge

@MainActor
final class UIStressTests: XCTestCase {
    func testControlWindowCreateCloseDoesNotLeakOrDuplicate() async {
        _ = NSApplication.shared
        weak var weakModel: AppModel?
        weak var weakController: ControlWindowController?
        weak var firstClosedWindow: NSWindow?

        do {
            let defaults = UserDefaults(suiteName: "LyromorphUIStressTests")!
            defaults.removePersistentDomain(forName: "LyromorphUIStressTests")
            defaults.set(true, forKey: "hasCompletedOnboarding")
            let legacy = UserDefaults(suiteName: "LuminaUIStressTests")!
            legacy.removePersistentDomain(forName: "LuminaUIStressTests")
            let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            defer { try? FileManager.default.removeItem(at: root) }
            let coordinator = MusicPlaybackCoordinator(
                observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
                scripting: PermissionScripting()
            )
            let model = AppModel(
                defaults: defaults,
                legacyDefaults: legacy,
                musicCoordinator: coordinator,
                cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
                legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
            )
            let controller = model.controlWindow
            weakModel = model
            weakController = controller

            await model.start()
            autoreleasepool {
                for index in 0..<25 {
                    controller.show()
                    XCTAssertNotNil(controller.window)
                    XCTAssertEqual(NSApp.windows.filter { $0.isVisible && $0.delegate === controller }.count, 1)
                    if index == 0 { firstClosedWindow = controller.window }
                    controller.window?.close()
                }
            }
            await model.stop()
            autoreleasepool { controller.window?.close() }
        }

        let drainDeadline = Date().addingTimeInterval(2)
        while (weakModel != nil || weakController != nil || firstClosedWindow != nil) && Date() < drainDeadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertNil(weakModel)
        XCTAssertNil(weakController)
        XCTAssertNil(firstClosedWindow, "first closed window: \(String(describing: firstClosedWindow))")
    }
}
