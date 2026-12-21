import XCTest
import AppKit
import SwiftUI
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge
import LyromorphLyrics
import LyromorphVisuals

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

    func testPreviewRestoresExactPriorPresentationState() {
        for initialMode in [PlayerViewMode.card, .immersive, .lyrics] {
            var state = PlayerPresentationState(mode: initialMode)
            let liveState = state

            state.startPreview()
            XCTAssertTrue(state.isPreviewing)
            XCTAssertEqual(state.mode, .lyrics)
            state.startPreview()
            state.stopPreview()

            XCTAssertEqual(state, liveState)
            state.stopPreview()
            XCTAssertEqual(state, liveState)
        }
    }

    func testPreviewClockFreezesWhenHiddenOrMotionIsNotAllowed() {
        XCTAssertEqual(
            PlayerPreviewTiming.position(elapsed: 8, isVisible: true, allowsMotion: true),
            8
        )
        XCTAssertEqual(
            PlayerPreviewTiming.position(elapsed: 8, isVisible: false, allowsMotion: true),
            0
        )
        XCTAssertEqual(
            PlayerPreviewTiming.position(elapsed: 8, isVisible: true, allowsMotion: false),
            0
        )
    }

    func testPreviewStartStopIsolatesLivePlaybackScriptingProvidersAndCache() async throws {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer {
            try? FileManager.default.removeItem(at: root)
        }
        let cacheDirectory = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacyCacheDirectory = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let liveLyrics = TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: "Live fixture", start: 0, end: 4)])],
            quality: .wordSynced,
            providerID: "lrclib"
        )
        let cache = DiskTrackCacheStore(directory: cacheDirectory, legacyDirectory: legacyCacheDirectory)
        try await cache.save(
            CachedTrackData(
                cachedAt: Date(timeIntervalSince1970: 1_700_000_000),
                lyrics: liveLyrics,
                enrichment: TrackEnrichment(cues: [], providerID: "fixture")
            ),
            for: Self.fixtureTrack
        )
        let scripting = PreviewCountingScripting(track: Self.fixtureTrack)
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting,
            clock: PreviewFixedClock()
        )
        let model = AppModel(
            defaults: Self.isolatedDefaults(prefix: "LyromorphPreviewIsolationTests"),
            legacyDefaults: Self.isolatedDefaults(prefix: "LuminaPreviewIsolationTests"),
            musicCoordinator: coordinator,
            cacheDirectory: cacheDirectory,
            legacyCacheDirectory: legacyCacheDirectory
        )
        defer { model.controlWindow.window?.close() }
        await model.start()
        let deadline = ContinuousClock.now + .seconds(2)
        while model.frameState.lyrics != liveLyrics && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(model.frameState.lyrics, liveLyrics)
        XCTAssertEqual(model.playback.track, Self.fixtureTrack)
        XCTAssertTrue(model.isPlaying)

        let callsBefore = await scripting.calls
        let playbackBefore = model.frameState.playback
        let lyricsBefore = model.frameState.lyrics
        let cacheBefore = try cacheContents(at: cacheDirectory)
        var presentation = PlayerPresentationState(mode: .immersive)

        presentation.startPreview()
        XCTAssertTrue(presentation.isPreviewing)
        presentation.stopPreview()
        XCTAssertFalse(presentation.isPreviewing)

        let callsAfter = await scripting.calls
        XCTAssertEqual(callsAfter, callsBefore, "Preview must not call scripting or transport")
        XCTAssertEqual(model.frameState.playback, playbackBefore)
        XCTAssertEqual(model.frameState.lyrics, lyricsBefore)
        XCTAssertEqual(try cacheContents(at: cacheDirectory), cacheBefore, "Preview must not touch cached track data")
        await model.stop()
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

    func testVisibleFocusedFavoriteButtonUsesSpaceForFavorite() async throws {
        let hosted = try await makeVisibleKeyboardPlayer(focus: .favorite)
        defer {
            hosted.window.close()
            hosted.model.controlWindow.window?.close()
            try? FileManager.default.removeItem(at: hosted.root)
        }
        let favoriteCallsBefore = await hosted.scripting.favoriteWriteCalls
        let playPauseCallsBefore = await hosted.scripting.playPauseCalls
        let previousCallsBefore = await hosted.scripting.previousTrackCalls

        try await sendHostedKey(" ", keyCode: 49, to: hosted.window)
        try await Task.sleep(for: .milliseconds(200))

        let favoriteCallsAfter = await hosted.scripting.favoriteWriteCalls
        let playPauseCallsAfter = await hosted.scripting.playPauseCalls
        let previousCallsAfter = await hosted.scripting.previousTrackCalls
        XCTAssertEqual(favoriteCallsAfter, favoriteCallsBefore + 1, "Space must activate focused Favorite")
        XCTAssertEqual(playPauseCallsAfter, playPauseCallsBefore, "Favorite must not invoke Play/Pause")
        XCTAssertEqual(previousCallsAfter, previousCallsBefore, "Favorite focus must not invoke Previous")
        try await finishKeyboardPlayer(hosted)
    }

    func testPendingFavoriteWriteRejectsSpaceAndAdditionalStarts() async throws {
        let hosted = try await makeVisibleKeyboardPlayer(focus: .favorite)
        defer {
            hosted.window.close()
            hosted.model.controlWindow.window?.close()
            try? FileManager.default.removeItem(at: hosted.root)
        }
        await hosted.scripting.setFavoriteWriteDelay(.milliseconds(400))

        try await sendHostedKey(" ", keyCode: 49, to: hosted.window)
        let firstWriteDeadline = ContinuousClock.now + .seconds(2)
        while await hosted.scripting.favoriteWriteCalls == 0 && ContinuousClock.now < firstWriteDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        let firstWriteCalls = await hosted.scripting.favoriteWriteCalls
        XCTAssertEqual(firstWriteCalls, 1, "Enabled Space must start exactly one Favorite write")
        XCTAssertTrue(hosted.model.isFavoriteWritePending)

        try await sendHostedKey(" ", keyCode: 49, to: hosted.window)
        hosted.model.transportActions().toggleFavorite()
        try await Task.sleep(for: .milliseconds(80))

        let pendingWriteCalls = await hosted.scripting.favoriteWriteCalls
        XCTAssertEqual(pendingWriteCalls, 1, "Pending Favorite Space and start calls must not start another write")
        XCTAssertTrue(hosted.model.isFavoriteWritePending)

        let pendingCompletionDeadline = ContinuousClock.now + .seconds(2)
        while hosted.model.isFavoriteWritePending && ContinuousClock.now < pendingCompletionDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(hosted.model.isFavoriteWritePending)

        await hosted.scripting.setFavoriteWriteDelay(nil)
        let enabledCallsBefore = await hosted.scripting.favoriteWriteCalls
        hosted.model.transportActions().toggleFavorite()
        let enabledWriteDeadline = ContinuousClock.now + .seconds(2)
        while await hosted.scripting.favoriteWriteCalls == enabledCallsBefore && ContinuousClock.now < enabledWriteDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        let enabledCallsAfter = await hosted.scripting.favoriteWriteCalls
        XCTAssertEqual(enabledCallsAfter, enabledCallsBefore + 1, "Enabled Favorite start must write exactly once")

        let enabledCompletionDeadline = ContinuousClock.now + .seconds(2)
        while hosted.model.isFavoriteWritePending && ContinuousClock.now < enabledCompletionDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(hosted.model.isFavoriteWritePending)
        try await finishKeyboardPlayer(hosted)
    }

    func testVisibleFocusedSliderUsesArrowKeysForAdjustment() async throws {
        let hosted = try await makeVisibleKeyboardPlayer(focus: .scrubber)
        defer {
            hosted.window.close()
            hosted.model.controlWindow.window?.close()
            try? FileManager.default.removeItem(at: hosted.root)
        }
        let seekCallsBefore = await hosted.scripting.seekCalls
        let nextCallsBefore = await hosted.scripting.nextTrackCalls
        let previousCallsBefore = await hosted.scripting.previousTrackCalls
        let playPauseCallsBefore = await hosted.scripting.playPauseCalls

        try await sendHostedKey("\u{F703}", keyCode: 124, to: hosted.window)
        try await Task.sleep(for: .milliseconds(200))

        let seekCallsAfter = await hosted.scripting.seekCalls
        let lastSeek = await hosted.scripting.lastSeek
        let nextCallsAfter = await hosted.scripting.nextTrackCalls
        let previousCallsAfter = await hosted.scripting.previousTrackCalls
        let playPauseCallsAfter = await hosted.scripting.playPauseCalls
        XCTAssertEqual(seekCallsAfter, seekCallsBefore + 1, "Slider arrow must seek")
        XCTAssertGreaterThan(lastSeek ?? 0, 0, "Slider arrow must adjust playback position")
        XCTAssertEqual(nextCallsAfter, nextCallsBefore, "Slider arrow must not invoke Next")
        XCTAssertEqual(previousCallsAfter, previousCallsBefore, "Slider arrow must not invoke Previous")
        XCTAssertEqual(playPauseCallsAfter, playPauseCallsBefore, "Slider arrow must not invoke Play/Pause")

        try await sendHostedKey("\u{F702}", keyCode: 123, to: hosted.window)
        try await Task.sleep(for: .milliseconds(200))

        let seekCallsAfterLeftArrow = await hosted.scripting.seekCalls
        let lastSeekAfterLeftArrow = await hosted.scripting.lastSeek
        let nextCallsAfterLeftArrow = await hosted.scripting.nextTrackCalls
        let previousCallsAfterLeftArrow = await hosted.scripting.previousTrackCalls
        let playPauseCallsAfterLeftArrow = await hosted.scripting.playPauseCalls
        XCTAssertEqual(seekCallsAfterLeftArrow, seekCallsAfter + 1, "Left Arrow must adjust the Slider")
        XCTAssertLessThan(lastSeekAfterLeftArrow ?? .infinity, lastSeek ?? 0, "Left Arrow must seek backward")

        try await sendHostedKey("\u{F702}", keyCode: 123, to: hosted.window)
        try await Task.sleep(for: .milliseconds(200))
        let lastSeekAfterClamp = await hosted.scripting.lastSeek
        XCTAssertEqual(lastSeekAfterClamp ?? -1, 0, accuracy: 0.001, "Left Arrow must clamp adjustment at the start")
        XCTAssertEqual(nextCallsAfterLeftArrow, nextCallsBefore, "Left Arrow must not invoke Next")
        XCTAssertEqual(previousCallsAfterLeftArrow, previousCallsBefore, "Left Arrow must not invoke Previous")
        XCTAssertEqual(playPauseCallsAfterLeftArrow, playPauseCallsBefore, "Left Arrow must not invoke Play/Pause")
        try await finishKeyboardPlayer(hosted)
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

    func testSettingsPanelPresentsTriggersPreviewAndResetsColorOverrides() async throws {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: Self.isolatedDefaults(prefix: "LyromorphVisualPanelTests"),
            legacyDefaults: Self.isolatedDefaults(prefix: "LuminaVisualPanelTests"),
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.controlWindow.window?.close() }

        model.settings.autoSyncColors = false
        model.settings.lyricTextOverride = LyromorphCore.RGBColor(red: 1, green: 0.2, blue: 0.2)
        model.settings.highlightOverride = LyromorphCore.RGBColor(red: 0.2, green: 1, blue: 0.2)
        model.settings.secondaryTextOverride = LyromorphCore.RGBColor(red: 0.2, green: 0.2, blue: 1)

        model.presentGlowSettings()
        XCTAssertTrue(model.showingGlowSettings)

        @MainActor
        final class PreviewTriggerBox {
            var state = PlayerPresentationState(mode: .card)
        }
        let trigger = PreviewTriggerBox()
        let panel = VisualSettingsPanel(
            settings: Binding(get: { model.settings }, set: { model.settings = $0 }),
            onTestLyrics: { Task { @MainActor in trigger.state.startPreview() } },
            onAdvancedSettings: {}
        )
        XCTAssertNotNil(ImageRenderer(content: panel.frame(width: 340, height: 640)).cgImage)

        VisualSettingsPanel.resetColors(in: &model.settings)
        XCTAssertTrue(model.settings.autoSyncColors)
        XCTAssertNil(model.settings.lyricTextOverride)
        XCTAssertNil(model.settings.highlightOverride)
        XCTAssertNil(model.settings.secondaryTextOverride)

        panel.onTestLyrics()
        await Task.yield()
        XCTAssertTrue(trigger.state.isPreviewing)
    }

    func testRequestingTestLyricsFromSettingsSignalsPreviewAndPreservesLiveState() {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = AppModel(
            defaults: Self.isolatedDefaults(prefix: "LyromorphTestLyricsRequestTests"),
            legacyDefaults: Self.isolatedDefaults(prefix: "LuminaTestLyricsRequestTests"),
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.controlWindow.window?.close() }

        let beforePlayback = model.frameState.playback
        let beforeLyrics = model.frameState.lyrics
        let beforeID = model.testLyricsRequestID

        model.requestTestLyricsPreview()

        XCTAssertEqual(model.testLyricsRequestID, beforeID + 1)
        XCTAssertEqual(model.controlWindow.window?.isVisible, true)
        XCTAssertEqual(model.frameState.playback, beforePlayback)
        XCTAssertEqual(model.frameState.lyrics, beforeLyrics)
    }

    private struct HostedKeyboardPlayer {
        let window: NSWindow
        let model: AppModel
        let scripting: PermissionScripting
        let root: URL
    }

    private func makeVisibleKeyboardPlayer(focus: PlayerTransportControl) async throws -> HostedKeyboardPlayer {
        _ = NSApplication.shared
        let scripting = PermissionScripting()
        await scripting.setTrack(Self.fixtureTrack)
        _ = await scripting.requestPermission()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let model = AppModel(
            defaults: Self.isolatedDefaults(prefix: "LyromorphVisibleKeyboardTests"),
            legacyDefaults: Self.isolatedDefaults(prefix: "LuminaVisibleKeyboardTests"),
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        await model.start()
        let trackDeadline = ContinuousClock.now + .seconds(2)
        while model.playback.track?.persistentID != Self.fixtureTrack.persistentID && ContinuousClock.now < trackDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(model.playback.track, Self.fixtureTrack)
        model.controlWindow.window?.close()
        model.settings.ambientMotionPaused = true
        NSApp.setActivationPolicy(.regular)
        NSRunningApplication.current.activate(options: [.activateAllWindows])

        let window = PlayerTestKeyWindow(
            contentRect: NSRect(x: 100, y: 100, width: 900, height: 650),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(
            rootView: PlayerView(model: model, initialMode: .immersive, initialTransportFocus: focus)
                .frame(width: 900, height: 650)
        )
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        try await Task.sleep(for: .milliseconds(100))
        return HostedKeyboardPlayer(window: window, model: model, scripting: scripting, root: root)
    }

    private func sendHostedKey(_ characters: String, keyCode: UInt16, to window: NSWindow) async throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: window.windowNumber,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: keyCode
        ))
        window.sendEvent(event)
        try await Task.sleep(for: .milliseconds(20))
        let keyUp = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyUp,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: window.windowNumber,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: keyCode
        ))
        window.sendEvent(keyUp)
        try await Task.sleep(for: .milliseconds(20))
    }

    private func finishKeyboardPlayer(_ hosted: HostedKeyboardPlayer) async throws {
        await hosted.model.stop()
        hosted.window.contentViewController = nil
        hosted.window.close()
        try await Task.sleep(for: .milliseconds(50))
    }

    private func cacheContents(at directory: URL) throws -> [String: Data] {
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        return try Dictionary(uniqueKeysWithValues: files.map { file in
            (file.lastPathComponent, try Data(contentsOf: file))
        })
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

private struct PreviewFixedClock: MonotonicClock {
    func now() -> TimeInterval { 100 }
}

private struct PreviewScriptingCalls: Equatable, Sendable {
    var playerPosition = 0
    var playerState = 0
    var currentTrack = 0
    var artworkData = 0
    var permissionStatus = 0
    var requestPermission = 0
    var playPause = 0
    var nextTrack = 0
    var previousTrack = 0
    var seek = 0
    var setFavorited = 0
}

private actor PreviewCountingScripting: MusicScripting {
    private let track: TrackMetadata
    private(set) var calls = PreviewScriptingCalls()

    init(track: TrackMetadata) {
        self.track = track
    }

    func playerPosition() async throws -> TimeInterval {
        calls.playerPosition += 1
        return 12
    }

    func playerState() async throws -> PlaybackState {
        calls.playerState += 1
        return .playing
    }

    func currentTrack() async throws -> TrackMetadata? {
        calls.currentTrack += 1
        return track
    }

    func artworkData() async throws -> Data? {
        calls.artworkData += 1
        return nil
    }

    func permissionStatus() async -> PermissionStatus {
        calls.permissionStatus += 1
        return .granted
    }

    func requestPermission() async -> PermissionStatus {
        calls.requestPermission += 1
        return .granted
    }

    func playPause() async throws { calls.playPause += 1 }
    func nextTrack() async throws { calls.nextTrack += 1 }
    func previousTrack() async throws { calls.previousTrack += 1 }
    func seek(to seconds: TimeInterval) async throws { calls.seek += 1 }
    func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws { calls.setFavorited += 1 }
}

private final class PlayerTestKeyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { true }
}
