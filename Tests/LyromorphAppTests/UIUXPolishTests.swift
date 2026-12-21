import XCTest
import AppKit
import SwiftUI
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge
import LyromorphVisuals

@MainActor
final class UIUXPolishTests: XCTestCase {
    private func makeSolidPNG(red: CGFloat, green: CGFloat, blue: CGFloat) -> Data {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 300,
            pixelsHigh: 300,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = ctx
        NSColor(calibratedRed: red, green: green, blue: blue, alpha: 1).setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: 300, height: 300)).fill()
        NSColor(calibratedRed: 1 - red, green: 1 - green, blue: 1 - blue, alpha: 0.25).setFill()
        NSBezierPath(ovalIn: NSRect(x: 60, y: 60, width: 180, height: 180)).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }

    private func renderPNG<V: View>(_ view: V, size: CGSize, name: String, directory: URL?) throws -> CGImage {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 2.0
        let image = try XCTUnwrap(renderer.cgImage, "Failed to render \(name)")
        XCTAssertEqual(image.width, Int(size.width * 2))
        XCTAssertEqual(image.height, Int(size.height * 2))
        if let directory {
            let rep = NSBitmapImageRep(cgImage: image)
            if let png = rep.representation(using: .png, properties: [:]) {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try png.write(to: directory.appending(path: "\(name).png"))
            }
        }
        return image
    }

    func testRedesignedViewsRenderCleanlyAcrossViewportsAndCovers() async throws {
        _ = NSApplication.shared
        let outDir = ProcessInfo.processInfo.environment["LYROMORPH_UI_DUMP_DIR"].map(URL.init(fileURLWithPath:))
        let root = FileManager.default.temporaryDirectory.appending(path: "lyromorph-uiux-\(UUID().uuidString)", directoryHint: .isDirectory)
        let suite = "LyromorphUIUXPolishTests.\(UUID().uuidString)"
        let legacySuite = "LuminaUIUXPolishTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let legacyDefaults = UserDefaults(suiteName: legacySuite)!
        defer {
            defaults.removePersistentDomain(forName: suite)
            legacyDefaults.removePersistentDomain(forName: legacySuite)
            try? FileManager.default.removeItem(at: root)
        }

        let darkArt = makeSolidPNG(red: 0.14, green: 0.11, blue: 0.32)
        let whiteArt = makeSolidPNG(red: 0.96, green: 0.96, blue: 0.97)
        let track = TrackMetadata(
            persistentID: "UIUX-DARK",
            title: "Crème Brûlée (feat. YoungBoy)",
            artist: "Don Toliver",
            album: "NITROUS",
            duration: 145,
            artworkData: darkArt,
            isFavorited: true
        )
        let scripting = UIUXMockMusicScripting(track: track, state: .playing, position: 42)
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacyDefaults,
            musicCoordinator: MusicPlaybackCoordinator(scripting: scripting),
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        defer { model.controlWindow.window?.close() }
        model.settings.selectedTheme = .styleGlide
        model.settings.ambientMotionPaused = true
        await model.start()
        defer { Task { await model.stop() } }

        let deadline = ContinuousClock.now + .seconds(2)
        while model.playback.track == nil && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        model.controlWindow.window?.close()

        // 1. Card — dark cover @ 400x600
        _ = try renderPNG(PlayerView(model: model, initialMode: .card), size: CGSize(width: 400, height: 600), name: "card_dark", directory: outDir)
        // 2. Card — min size @ 360x520
        _ = try renderPNG(PlayerView(model: model, initialMode: .card), size: CGSize(width: 360, height: 520), name: "card_min", directory: outDir)
        // 3. Immersive — dark cover @ 400x600
        _ = try renderPNG(PlayerView(model: model, initialMode: .immersive), size: CGSize(width: 400, height: 600), name: "immersive_dark", directory: outDir)
        // 4. Lyrics empty state @ 400x600
        _ = try renderPNG(PlayerView(model: model, initialMode: .lyrics), size: CGSize(width: 400, height: 600), name: "lyrics_empty", directory: outDir)

        // 5. Card & Immersive — pure bright-white cover contrast test
        let whiteTrack = TrackMetadata(
            persistentID: "UIUX-WHITE",
            title: "NITROUS",
            artist: "Don Toliver",
            album: "NITROUS",
            duration: 155,
            artworkData: whiteArt,
            isFavorited: false
        )
        await scripting.setTrack(whiteTrack)
        await model.musicCoordinator.engine.refresh()
        let whiteDeadline = ContinuousClock.now + .seconds(2)
        while model.playback.track?.persistentID != "UIUX-WHITE" && ContinuousClock.now < whiteDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        _ = try renderPNG(PlayerView(model: model, initialMode: .card), size: CGSize(width: 400, height: 600), name: "card_white", directory: outDir)
        _ = try renderPNG(PlayerView(model: model, initialMode: .immersive), size: CGSize(width: 400, height: 600), name: "immersive_white", directory: outDir)

        // 6. VisualSettingsPanel, QuickSwitcherView, OnboardingView
        let settingsPanel = VisualSettingsPanel(
            settings: .constant(model.settings),
            onTestLyrics: {},
            onAdvancedSettings: {}
        )
        _ = try renderPNG(settingsPanel, size: CGSize(width: 364, height: 680), name: "visual_settings", directory: outDir)

        let switcher = QuickSwitcherView(
            profiles: model.allSceneProfiles,
            activeTheme: model.settings.selectedTheme,
            onSelectProfile: { _ in },
            onSelectTheme: { _ in },
            onDismiss: {}
        )
        _ = try renderPNG(switcher, size: CGSize(width: 540, height: 420), name: "quick_switcher", directory: outDir)

        _ = try renderPNG(OnboardingView(model: model), size: CGSize(width: 520, height: 400), name: "onboarding", directory: outDir)

        // 7. Also snapshot via AppKit NSHostingView when dumping screenshots so ScrollView/Menu/TextField render for real
        if let outDir {
            try dumpHostedPNG(settingsPanel, size: CGSize(width: 364, height: 680), name: "visual_settings_hosted", directory: outDir, dark: true)
            try dumpHostedPNG(switcher, size: CGSize(width: 540, height: 420), name: "quick_switcher_hosted", directory: outDir, dark: true)
            try dumpHostedPNG(OnboardingView(model: model), size: CGSize(width: 520, height: 400), name: "onboarding_hosted", directory: outDir, dark: true)
        }
    }

    private func dumpHostedPNG<V: View>(_ view: V, size: CGSize, name: String, directory: URL, dark: Bool) throws {
        let hosting = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        hosting.layoutSubtreeIfNeeded()
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try png.write(to: directory.appending(path: "\(name).png"))
        }
    }
}

private actor UIUXMockMusicScripting: MusicScripting {
    var track: TrackMetadata?
    let state: PlaybackState
    let position: TimeInterval

    init(track: TrackMetadata?, state: PlaybackState, position: TimeInterval) {
        self.track = track
        self.state = state
        self.position = position
    }

    func setTrack(_ newTrack: TrackMetadata?) { track = newTrack }
    func playerPosition() async throws -> TimeInterval { position }
    func playerState() async throws -> PlaybackState { state }
    func currentTrack() async throws -> TrackMetadata? { track }
    func artworkData() async throws -> Data? { track?.artworkData }
    func permissionStatus() async -> PermissionStatus { .granted }
    func requestPermission() async -> PermissionStatus { .granted }
    func playPause() async throws {}
    func nextTrack() async throws {}
    func previousTrack() async throws {}
    func seek(to seconds: TimeInterval) async throws {}
}
