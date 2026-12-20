import XCTest
import AppKit
@testable import Lyromorph
import LyromorphMusicBridge

@MainActor
final class AppStartupTests: XCTestCase {
    func testAppInitStartsModelAndPresentsControlWindow() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphAppStartupTests")!
        defaults.removePersistentDomain(forName: "LyromorphAppStartupTests")
        let legacy = UserDefaults(suiteName: "LuminaAppStartupTests")!
        legacy.removePersistentDomain(forName: "LuminaAppStartupTests")
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let scripting = PermissionScripting()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )

        let app = LyromorphApp(model: model)
        defer { app.model.controlWindow.window?.close() }
        let deadline = ContinuousClock.now + .seconds(2)
        while app.model.controlWindow.window == nil && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        XCTAssertTrue(app.model.hasStarted)
        XCTAssertEqual(app.model.controlWindow.window?.isVisible, true)
        await coordinator.stop()
    }

    func testControlWindowAppearsBeforePermissionLookupFinishes() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphLaunchOrderingTests")!
        defaults.removePersistentDomain(forName: "LyromorphLaunchOrderingTests")
        let legacy = UserDefaults(suiteName: "LuminaLaunchOrderingTests")!
        legacy.removePersistentDomain(forName: "LuminaLaunchOrderingTests")
        let scripting = PermissionScripting()
        await scripting.setPermissionDelay(.milliseconds(250))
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
        defer { model.controlWindow.window?.close() }

        let startTask = Task { await model.start() }
        try await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(model.controlWindow.window?.isVisible, true)
        XCTAssertTrue(model.controlWindow.isHostingPlayer)
        await startTask.value
        XCTAssertFalse(model.isCheckingForUpdates)
        XCTAssertNil(model.updateCheckResult)
        await coordinator.stop()
    }

    func testAppStartupNeverStartsBackgroundUpdateCheck() async throws {
        _ = NSApplication.shared
        final class CountingUpdateProtocol: URLProtocol, @unchecked Sendable {
            nonisolated(unsafe) static var requestCount = 0
            override class func canInit(with request: URLRequest) -> Bool { true }
            override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
            override func startLoading() {
                Self.requestCount += 1
                client?.urlProtocol(self, didFailWithError: URLError(.cancelled))
            }
            override func stopLoading() {}
        }
        CountingUpdateProtocol.requestCount = 0
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [CountingUpdateProtocol.self]
        let checker = UpdateChecker(currentVersion: "1.0.0", session: URLSession(configuration: config))

        let defaults = UserDefaults(suiteName: "LyromorphNoBackgroundUpdateTests")!
        defaults.removePersistentDomain(forName: "LyromorphNoBackgroundUpdateTests")
        let legacy = UserDefaults(suiteName: "LuminaNoBackgroundUpdateTests")!
        legacy.removePersistentDomain(forName: "LuminaNoBackgroundUpdateTests")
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
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory),
            updateChecker: checker
        )
        defer { model.controlWindow.window?.close() }

        await model.start()
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(CountingUpdateProtocol.requestCount, 0)
        XCTAssertFalse(model.isCheckingForUpdates)
        XCTAssertNil(model.updateCheckResult)
        await model.stop()
    }
}
