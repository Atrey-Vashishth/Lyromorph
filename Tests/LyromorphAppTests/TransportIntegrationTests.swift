import XCTest
import AppKit
@testable import Lyromorph
import LyromorphCore
import LyromorphVisuals
import LyromorphMusicBridge

@MainActor
final class TransportIntegrationTests: XCTestCase {
    func testScrubCompletionReachesMusicScripting() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphTransportIntegrationTests")!
        defaults.removePersistentDomain(forName: "LyromorphTransportIntegrationTests")
        let legacy = UserDefaults(suiteName: "LuminaTransportIntegrationTests")!
        legacy.removePersistentDomain(forName: "LuminaTransportIntegrationTests")
        let scripting = PermissionScripting()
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

        var scrubbing = PlaybackScrubbing()
        scrubbing.update(42)
        completeScrubbing(&scrubbing) { model.transportActions().seek($0) }
        let deadline = ContinuousClock.now + .seconds(2)
        while await scripting.seekCalls == 0 && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        let lastSeek = await scripting.lastSeek
        let seekCalls = await scripting.seekCalls
        XCTAssertEqual(lastSeek, 42)
        XCTAssertEqual(seekCalls, 1)
        await coordinator.stop()
    }

    func testSeekFailureSurfacesTransportError() async throws {
        _ = NSApplication.shared
        let defaults = UserDefaults(suiteName: "LyromorphSeekFailureTests")!
        defaults.removePersistentDomain(forName: "LyromorphSeekFailureTests")
        let legacy = UserDefaults(suiteName: "LuminaSeekFailureTests")!
        legacy.removePersistentDomain(forName: "LuminaSeekFailureTests")
        let scripting = PermissionScripting()
        await scripting.setTransportError(TransportTestError.expected)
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

        model.transportActions().seek(42)
        let deadline = ContinuousClock.now + .seconds(2)
        while model.connectionTestStatus.isEmpty && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        let seekCalls = await scripting.seekCalls
        let lastSeek = await scripting.lastSeek
        XCTAssertEqual(seekCalls, 1)
        XCTAssertEqual(lastSeek, 42)
        XCTAssertEqual(model.connectionTestStatus, "Playback control failed. Check Apple Music or Spotify automation permission.")
        await coordinator.stop()
    }

    func testFavoriteCompletionRefreshesAuthoritativeValue() async throws {
        let scripting = PermissionScripting()
        await scripting.setTrack(Self.favoriteTrack(id: "TRACK-A"))
        let (model, root) = try await makeStartedModel(scripting: scripting)
        defer { try? FileManager.default.removeItem(at: root) }
        try await waitForTrack("TRACK-A", in: model)
        let readsBeforeWrite = await scripting.currentTrackCalls
        await scripting.setFavoriteWriteDelay(.milliseconds(50))

        model.transportActions().toggleFavorite()
        let writeDeadline = ContinuousClock.now + .seconds(2)
        while await scripting.favoriteWriteCalls == 0 && ContinuousClock.now < writeDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertTrue(model.isFavoriteWritePending)
        try await waitForFavoriteCompletion(in: model)

        let writeCalls = await scripting.favoriteWriteCalls
        let writtenTrackID = await scripting.lastFavoriteTrackID
        let writtenValue = await scripting.lastFavoriteValue
        let readsAfterWrite = await scripting.currentTrackCalls
        XCTAssertEqual(writeCalls, 1)
        XCTAssertEqual(writtenTrackID, "TRACK-A")
        XCTAssertEqual(writtenValue, true)
        XCTAssertGreaterThan(readsAfterWrite, readsBeforeWrite)
        XCTAssertEqual(model.playback.track?.persistentID, "TRACK-A")
        XCTAssertEqual(model.playback.track?.isFavorited, true)
        XCTAssertEqual(model.connectionTestStatus, "")
        await model.stop()
    }

    func testFavoriteFailurePreservesCurrentTrackAndSurfacesError() async throws {
        let scripting = PermissionScripting()
        await scripting.setTrack(Self.favoriteTrack(id: "TRACK-A"))
        await scripting.setFavoriteWriteError(TransportTestError.expected)
        let (model, root) = try await makeStartedModel(scripting: scripting)
        defer { try? FileManager.default.removeItem(at: root) }
        try await waitForTrack("TRACK-A", in: model)
        let readsBeforeWrite = await scripting.currentTrackCalls

        model.transportActions().toggleFavorite()
        let writeDeadline = ContinuousClock.now + .seconds(2)
        while await scripting.favoriteWriteCalls == 0 && ContinuousClock.now < writeDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try await waitForFavoriteCompletion(in: model)

        let writeCalls = await scripting.favoriteWriteCalls
        let readsAfterWrite = await scripting.currentTrackCalls
        XCTAssertEqual(writeCalls, 1)
        XCTAssertEqual(readsAfterWrite, readsBeforeWrite)
        XCTAssertEqual(model.playback.track?.persistentID, "TRACK-A")
        XCTAssertEqual(model.playback.track?.isFavorited, false)
        XCTAssertEqual(model.connectionTestStatus, "Playback control failed. Check Apple Music or Spotify automation permission.")
        await model.stop()
    }

    func testLateFavoriteCompletionCannotOverwriteNewerTrack() async throws {
        let scripting = PermissionScripting()
        await scripting.setTrack(Self.favoriteTrack(id: "TRACK-A"))
        let (model, root) = try await makeStartedModel(scripting: scripting)
        defer { try? FileManager.default.removeItem(at: root) }
        try await waitForTrack("TRACK-A", in: model)
        await scripting.setFavoriteWriteDelay(.milliseconds(150))

        model.transportActions().toggleFavorite()
        let writeDeadline = ContinuousClock.now + .seconds(2)
        while await scripting.favoriteWriteCalls == 0 && ContinuousClock.now < writeDeadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        let startedWriteCalls = await scripting.favoriteWriteCalls
        XCTAssertEqual(startedWriteCalls, 1)
        XCTAssertTrue(model.isFavoriteWritePending)

        await scripting.setTrack(Self.favoriteTrack(id: "TRACK-B"))
        await model.musicCoordinator.engine.refresh()
        try await waitForTrack("TRACK-B", in: model)
        try await waitForFavoriteCompletion(in: model)

        let writtenTrackID = await scripting.lastFavoriteTrackID
        let writtenValue = await scripting.lastFavoriteValue
        XCTAssertEqual(writtenTrackID, "TRACK-A")
        XCTAssertEqual(writtenValue, true)
        XCTAssertEqual(model.playback.track?.persistentID, "TRACK-B")
        XCTAssertEqual(model.playback.track?.isFavorited, false)
        XCTAssertEqual(model.connectionTestStatus, "")
        await model.stop()
    }

    func testFavoriteWithoutTrackDoesNotScript() async throws {
        let scripting = PermissionScripting()
        await scripting.setTrack(nil)
        let (model, root) = try await makeStartedModel(scripting: scripting)
        defer { try? FileManager.default.removeItem(at: root) }

        model.transportActions().toggleFavorite()
        try await Task.sleep(for: .milliseconds(50))

        let writeCalls = await scripting.favoriteWriteCalls
        XCTAssertEqual(writeCalls, 0)
        XCTAssertFalse(model.isFavoriteWritePending)
        XCTAssertNil(model.playback.track)
        await model.stop()
    }

    func testFavoriteDecodingDefaultsToFalseForLegacyTrack() throws {
        let data = Data("""
        {
          "persistentID": "TRACK-A",
          "title": "Track A",
          "artist": "Artist",
          "album": "Album",
          "duration": 120
        }
        """.utf8)

        let track = try JSONDecoder().decode(TrackMetadata.self, from: data)

        XCTAssertFalse(track.isFavorited)
    }

    private static func favoriteTrack(id: String) -> TrackMetadata {
        TrackMetadata(
            persistentID: id,
            title: id,
            artist: "Artist",
            album: "Album",
            duration: 120,
            isFavorited: false
        )
    }

    private func makeStartedModel(scripting: PermissionScripting) async throws -> (AppModel, URL) {
        _ = NSApplication.shared
        let suiteName = "LyromorphFavoriteTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let legacySuiteName = "LuminaFavoriteTests-\(UUID().uuidString)"
        let legacy = UserDefaults(suiteName: legacySuiteName)!
        legacy.removePersistentDomain(forName: legacySuiteName)
        _ = await scripting.requestPermission()
        let coordinator = MusicPlaybackCoordinator(
            observer: MusicNotificationObserver(center: DistributedNotificationCenter()),
            scripting: scripting
        )
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let model = AppModel(
            defaults: defaults,
            legacyDefaults: legacy,
            musicCoordinator: coordinator,
            cacheDirectory: root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory),
            legacyCacheDirectory: root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        )
        await model.start()
        return (model, root)
    }

    private func waitForTrack(_ trackID: String, in model: AppModel) async throws {
        let deadline = ContinuousClock.now + .seconds(2)
        while model.playback.track?.persistentID != trackID && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertEqual(model.playback.track?.persistentID, trackID)
    }

    private func waitForFavoriteCompletion(in model: AppModel) async throws {
        let deadline = ContinuousClock.now + .seconds(2)
        while model.isFavoriteWritePending && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(model.isFavoriteWritePending)
    }
}

private enum TransportTestError: Error {
    case expected
}
