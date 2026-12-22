import AppKit
import XCTest
@testable import Lyromorph
import LyromorphCore
import LyromorphLyrics
import LyromorphMusicBridge

@MainActor
final class StudioFeaturesIntegrationTests: XCTestCase {
    func testThemePinningTranslationCandidateSelectionAndLaunchAtLogin() async throws {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appending(path: "LyromorphStudio-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let suiteName = "LyromorphStudioTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let launchManager = NoOpLaunchAtLoginManager()
        let track = TrackMetadata(persistentID: "STUDIO-T1", title: "Track", artist: "Artist", album: "Album", duration: 180)
        let scripting = PermissionScripting()
        _ = await scripting.requestPermission()
        await scripting.setTrack(track)
        let coordinator = MusicPlaybackCoordinator(scripting: scripting)

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: nil,
            musicCoordinator: coordinator,
            launchAtLoginManager: launchManager,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        await model.start()
        defer {
            model.controlWindow.window?.close()
        }

        let deadline = ContinuousClock.now + .seconds(2)
        while model.playback.track?.persistentID != "STUDIO-T1" && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertEqual(model.playback.track?.persistentID, "STUDIO-T1")

        // Launch at login wiring
        model.settings.launchAtLogin = true
        XCTAssertTrue(launchManager.isEnabled)
        XCTAssertEqual(launchManager.setCalls, [true])

        // Per-track theme pinning
        model.settings.selectedTheme = .styleVisual
        model.pinCurrentThemeForTrack()
        XCTAssertTrue(model.isCurrentTrackThemePinned)
        XCTAssertEqual(model.settings.pinnedThemesByTrackID["STUDIO-T1"], .styleVisual)
        model.unpinCurrentTrackTheme()
        XCTAssertFalse(model.isCurrentTrackThemePinned)

        // Translation storage scoped to track + language
        model.settings.showLyricTranslation = true
        model.settings.translationTargetLanguage = "en"
        model.applyTranslatedLines([0: "Hello translated"], forTrackID: "STUDIO-T1", language: "en")
        let translatedFrame = model.frameState(for: CGSize(width: 800, height: 600))
        XCTAssertTrue(translatedFrame.showTranslation)
        XCTAssertEqual(translatedFrame.translatedLines[0], "Hello translated")

        // Wrong language / track ID ignored
        model.applyTranslatedLines([0: "Ignored"], forTrackID: "OTHER", language: "en")
        XCTAssertEqual(model.translatedLines[0], "Hello translated")

        // Candidate selection applies immediately and locks providerID to user-imported
        let chosenLyrics = TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: "Picked", start: 0, end: 2)], start: 0, end: 2)],
            quality: .lineInterpolated,
            providerID: "lrclib"
        )
        let candidate = LyricsCandidate(
            id: "cand-1",
            title: "Track",
            artist: "Artist",
            album: "Album",
            duration: 180,
            quality: .lineInterpolated,
            providerID: "lrclib",
            lyrics: chosenLyrics
        )
        await model.selectLyricsCandidate(candidate)
        XCTAssertEqual(model.frameState.lyrics?.providerID, LocalLyricsImporter.providerID)
        XCTAssertEqual(model.frameState.lyrics?.lines.first?.text, "Picked")

        await model.stop()
        model.controlWindow.window?.close()
    }
}
