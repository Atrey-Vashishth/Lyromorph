import AppKit
import XCTest
@testable import Lyromorph
import LyromorphCore
import LyromorphMusicBridge

@MainActor
final class AtelierFeaturesIntegrationTests: XCTestCase {
    func testJournalBookmarksHistoryTapSyncSleepTimerAndDeepLinks() async throws {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appending(path: "LyromorphAtelier-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let suiteName = "LyromorphAtelierTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let journalURL = root.appending(path: "journal.json")
        let store = LyricJournalStore(fileURL: journalURL)
        let track = TrackMetadata(persistentID: "ATELIER-1", title: "Dawn", artist: "Artist", album: "Sky", duration: 210)
        store.recordTrack(track)
        store.recordTrack(track)
        store.addQuote(SavedLyricQuote(text: "Rise slowly", trackID: track.persistentID, trackTitle: track.title, artist: track.artist, album: track.album, timestamp: 14))
        // Deduplicate identical quote
        store.addQuote(SavedLyricQuote(text: "Rise slowly", trackID: track.persistentID, trackTitle: track.title, artist: track.artist, album: track.album, timestamp: 14))

        let reloaded = LyricJournalStore(fileURL: journalURL)
        XCTAssertEqual(reloaded.snapshot.quotes.count, 1)
        XCTAssertEqual(reloaded.snapshot.history.first?.playCount, 2)

        let scripting = PermissionScripting()
        _ = await scripting.requestPermission()
        await scripting.setTrack(track)
        let coordinator = MusicPlaybackCoordinator(scripting: scripting)

        let model = AppModel(
            defaults: defaults,
            legacyDefaults: nil,
            musicCoordinator: coordinator,
            launchAtLoginManager: NoOpLaunchAtLoginManager(),
            cacheDirectory: root.appending(path: "Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Legacy", directoryHint: .isDirectory),
            journalURL: root.appending(path: "app-journal.json")
        )
        await model.start()
        defer { model.controlWindow.window?.close() }

        let deadline = ContinuousClock.now + .seconds(2)
        while model.playback.track?.persistentID != "ATELIER-1" && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertEqual(model.playback.track?.persistentID, "ATELIER-1")
        XCTAssertEqual(model.listeningHistory.first?.trackID, "ATELIER-1")

        // Tap-to-Time save applies lyrics and marks provider as user-imported
        var session = TapToTimeSession(lines: ["Golden morning", "Still quiet"])
        session.stampCurrentLine(at: 0)
        session.stampCurrentLine(at: 4)
        await model.saveTapToTimeLyrics(session.buildTimedLyrics(trackDuration: 210))
        XCTAssertEqual(model.frameState.lyrics?.lines.first?.text, "Golden morning")

        // Bookmark current lyric line (⌘B)
        let saved = model.bookmarkCurrentLyricLine()
        XCTAssertEqual(saved?.text, "Golden morning")
        XCTAssertEqual(model.savedQuotes.count, 1)

        // Delete quote & clear history
        if let id = saved?.id { model.deleteSavedQuote(id: id) }
        XCTAssertTrue(model.savedQuotes.isEmpty)
        model.clearListeningHistory()
        XCTAssertTrue(model.listeningHistory.isEmpty)

        // Sleep timer start & cancel
        model.startSleepTimer(.minutes(15))
        XCTAssertEqual(model.sleepTimerMode, .minutes(15))
        XCTAssertNotNil(model.sleepTimerRemainingSeconds)
        model.cancelSleepTimer()
        XCTAssertEqual(model.sleepTimerMode, .off)
        XCTAssertNil(model.sleepTimerRemainingSeconds)

        // Deep links
        XCTAssertTrue(model.handleDeepLink(URL(string: "lyromorph://theme/styleHalo")!))
        XCTAssertEqual(model.settings.selectedTheme, .styleHalo)
        XCTAssertTrue(model.handleDeepLink(URL(string: "lyromorph://sleep/30")!))
        XCTAssertEqual(model.sleepTimerMode, .minutes(30))
        XCTAssertTrue(model.handleDeepLink(URL(string: "lyromorph://sleep/off")!))
        XCTAssertEqual(model.sleepTimerMode, .off)
        XCTAssertFalse(model.handleDeepLink(URL(string: "lyromorph://unknown")!))

        await model.stop()
        model.controlWindow.window?.close()
    }
}
