import XCTest
import AppKit
import SwiftUI
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge

@MainActor
final class PlayerPresentationTests: XCTestCase {
    func testCardImmersiveCardTransition() {
        var state = PlayerPresentationState()
        XCTAssertEqual(state.mode, .card)

        state.toggleImmersive()
        XCTAssertEqual(state.mode, .immersive)
        state.toggleImmersive()
        XCTAssertEqual(state.mode, .card)
    }

    func testCardLyricsCardTransition() {
        var state = PlayerPresentationState()

        state.toggleLyrics()
        XCTAssertEqual(state.mode, .lyrics)
        state.toggleLyrics()
        XCTAssertEqual(state.mode, .card)
    }

    func testImmersiveLyricsImmersiveTransition() {
        var state = PlayerPresentationState()
        state.toggleImmersive()

        state.toggleLyrics()
        XCTAssertEqual(state.mode, .lyrics)
        state.toggleLyrics()
        XCTAssertEqual(state.mode, .immersive)
    }

    func testRepeatedLyricsTogglesNeverLoseReturnMode() {
        for initialMode in [PlayerViewMode.card, .immersive] {
            var state = PlayerPresentationState(mode: initialMode)
            for _ in 0..<4 {
                state.toggleLyrics()
                XCTAssertEqual(state.mode, .lyrics)
                state.toggleLyrics()
                XCTAssertEqual(state.mode, initialMode)
            }
        }
    }

    func testHiddenImmersiveControlsReclaimFocusAndOperateWithSpaceKey() async throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.regular)
        let scripting = PermissionScripting()
        await scripting.setTrack(Self.fixtureTrack)
        _ = await scripting.requestPermission()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: Self.isolatedDefaults(prefix: "LyromorphPlayerKeyboardTests"),
            legacyDefaults: Self.isolatedDefaults(prefix: "LuminaPlayerKeyboardTests"),
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        await model.start()
        defer {
            model.controlWindow.window?.close()
        }
        let trackDeadline = ContinuousClock.now + .seconds(2)
        while model.playback.track?.persistentID != Self.fixtureTrack.persistentID && ContinuousClock.now < trackDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(model.playback.track, Self.fixtureTrack)
        model.controlWindow.window?.close()
        NSApp.setActivationPolicy(.regular)
        NSRunningApplication.current.activate(options: [.activateAllWindows])

        let hostWindow = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: 900, height: 650),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        hostWindow.isReleasedWhenClosed = false
        let hostingController = NSHostingController(
            rootView: PlayerView(model: model, initialMode: .immersive).frame(width: 900, height: 650)
        )
        hostWindow.contentViewController = hostingController
        hostWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        defer { hostWindow.close() }
        try await Task.sleep(for: .milliseconds(100))
        hostWindow.makeFirstResponder(hostWindow)

        try await Task.sleep(for: .milliseconds(3_600))

        let recoveredResponder = hostWindow.firstResponder
        XCTAssertFalse(recoveredResponder === hostWindow, "Player root must reclaim focus after hiding transport")
        XCTAssertTrue(recoveredResponder is NSView, "Player root must be an NSView key-event recipient")

        let playPauseCallsBeforeKey = await scripting.playPauseCalls
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: hostWindow.windowNumber,
            context: nil,
            characters: " ",
            charactersIgnoringModifiers: " ",
            isARepeat: false,
            keyCode: 49
        ))
        hostWindow.sendEvent(event)
        let transportDeadline = ContinuousClock.now + .seconds(1)
        while await scripting.playPauseCalls == playPauseCallsBeforeKey && ContinuousClock.now < transportDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        let playPauseCallsAfterKey = await scripting.playPauseCalls
        XCTAssertEqual(playPauseCallsAfterKey, playPauseCallsBeforeKey + 1)
        await model.stop()
        hostWindow.contentViewController = nil
        hostWindow.close()
        try await Task.sleep(for: .milliseconds(50))
    }

    func testRepeatedIdleChecksBalanceCursorHideAndReveal() {
        var state = PlayerImmersiveControlsState()

        let hideResults = (0..<3).map { _ in
            state.hideIfNeeded(idleTime: 3, isScrubbing: false, hasFocusedControl: false)
        }

        XCTAssertEqual(hideResults, [true, false, false])
        XCTAssertTrue(state.reveal())
        XCTAssertFalse(state.reveal())
        XCTAssertTrue(state.isVisible)
    }

    func testPlayerRendersRealFixtureAtBothSizesInEveryMode() async throws {
        _ = NSApplication.shared
        let scripting = PermissionScripting()
        await scripting.setTrack(Self.fixtureTrack)
        _ = await scripting.requestPermission()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: Self.isolatedDefaults(prefix: "LyromorphPlayerPresentationTests"),
            legacyDefaults: Self.isolatedDefaults(prefix: "LuminaPlayerPresentationTests"),
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        model.settings.selectedTheme = .styleGlide
        await model.start()
        defer { model.controlWindow.window?.close() }
        let deadline = ContinuousClock.now + .seconds(2)
        while model.playback.track?.persistentID != Self.fixtureTrack.persistentID && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(model.playback.track, Self.fixtureTrack)
        model.controlWindow.window?.close()

        for size in [CGSize(width: 360, height: 560), CGSize(width: 900, height: 650)] {
            for mode in [PlayerViewMode.card, .immersive, .lyrics] {
                let view = PlayerView(model: model, initialMode: mode)
                    .frame(width: size.width, height: size.height)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 1
                let image = try XCTUnwrap(renderer.cgImage, "\(mode) at \(size)")
                XCTAssertEqual(image.width, Int(size.width), "\(mode) at \(size)")
                XCTAssertEqual(image.height, Int(size.height), "\(mode) at \(size)")
            }
        }
        XCTAssertEqual(model.settings.selectedTheme, .styleGlide)

        let controls: [(String, AnyView)] = [
            ("Favorite", AnyView(PlayerFavoriteButton(model: model).frame(width: 64, height: 44))),
            ("Lyrics", AnyView(PlayerLyricsButton(action: {}).frame(width: 120, height: 44))),
            ("Settings", AnyView(PlayerSettingsButton(model: model).frame(width: 120, height: 44)))
        ]
        for (name, control) in controls {
            XCTAssertNotNil(ImageRenderer(content: control).cgImage, name)
        }

        let lyricStage = PlayerLyricsStage(
            model: model,
            state: model.frameState(for: CGSize(width: 900, height: 650)),
            isActive: false
        )
        XCTAssertEqual(lyricStage.theme, .styleGlide)
        XCTAssertNotNil(ImageRenderer(content: lyricStage.frame(width: 900, height: 650)).cgImage)
        XCTAssertEqual(model.settings.selectedTheme, .styleGlide)
        await model.stop()
    }

    private static let fixtureTrack = TrackMetadata(
        persistentID: "PLAYER-FIXTURE",
        title: "Night Drive",
        artist: "Lyromorph Fixture",
        album: "Neon Studies",
        duration: 180,
        artworkData: fixtureArtwork(),
        isFavorited: false
    )

    private static func fixtureArtwork() -> Data {
        let image = NSImage(size: NSSize(width: 96, height: 96))
        image.lockFocus()
        NSColor(calibratedRed: 0.12, green: 0.3, blue: 0.72, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: 96, height: 96).fill()
        NSColor(calibratedRed: 0.9, green: 0.35, blue: 0.5, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: 22, y: 22, width: 52, height: 52)).fill()
        image.unlockFocus()
        return image.tiffRepresentation!
    }

    private static func isolatedDefaults(prefix: String) -> UserDefaults {
        let suiteName = "\(prefix)-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
