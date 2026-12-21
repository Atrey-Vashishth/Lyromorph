import AppKit
import XCTest
@testable import LyromorphMusicBridge
import LyromorphCore

final class PlaybackSyncEngineTests: XCTestCase {
    func testPlayingInterpolationUsesMonotonicDelta() async {
        let scripting = MockMusicScripting()
        let clock = TestClock(now: 100)
        let engine = PlaybackSyncEngine(scripting: scripting, clock: clock)
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10, at: 100)

        let position = await engine.interpolatedPosition(at: 112.25)
        XCTAssertEqual(position, 22.25, accuracy: 0.000_001)
    }

    func testPauseFreezesAndResumeContinuesFromAnchor() async {
        let engine = PlaybackSyncEngine(scripting: MockMusicScripting(), clock: TestClock(now: 100))
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10, at: 100)
        await engine.reanchor(track: .bridgeFixture, state: .paused, position: 12, at: 102)

        let paused = await engine.interpolatedPosition(at: 150)
        XCTAssertEqual(paused, 12, accuracy: 0.000_001)

        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 12, at: 150)
        let resumed = await engine.interpolatedPosition(at: 151.5)
        XCTAssertEqual(resumed, 13.5, accuracy: 0.000_001)
    }

    func testDriftAbove80MillisecondsSnaps() async {
        let scripting = MockMusicScripting()
        await scripting.setPosition(20.081)
        let clock = TestClock(now: 100)
        let engine = PlaybackSyncEngine(scripting: scripting, clock: clock)
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10, at: 90)

        await engine.performDriftCheck()
        let position = await engine.interpolatedPosition(at: 100)
        XCTAssertEqual(position, 20.081, accuracy: 0.000_001)
    }

    func testDriftAtOrBelow80MillisecondsIsIgnored() async {
        let scripting = MockMusicScripting()
        await scripting.setPosition(20.080)
        let clock = TestClock(now: 100)
        let engine = PlaybackSyncEngine(scripting: scripting, clock: clock)
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10, at: 90)

        await engine.performDriftCheck()
        let position = await engine.interpolatedPosition(at: 100)
        XCTAssertEqual(position, 20, accuracy: 0.000_001)
    }

    func testTrackChangeResetsAnchorAndPosition() async {
        let engine = PlaybackSyncEngine(scripting: MockMusicScripting(), clock: TestClock(now: 100))
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 100, at: 100)
        var other = TrackMetadata.bridgeFixture
        other.persistentID = "OTHER"
        await engine.reanchor(track: other, state: .playing, position: 0, at: 110)

        let snapshot = await engine.currentSnapshot()
        XCTAssertEqual(snapshot.track?.persistentID, "OTHER")
        XCTAssertEqual(snapshot.position, 0)
        let later = await engine.interpolatedPosition(at: 111)
        XCTAssertEqual(later, 1, accuracy: 0.000_001)
    }

    func testDriftMeasurementUsesAppleEventMidpointNotResponseTime() async {
        let scripting = MockMusicScripting()
        await scripting.setPosition(19.990)
        let clock = TestClock(now: 100)
        await scripting.setOnPlayerPosition { clock.advance(to: 100.1) }
        let engine = PlaybackSyncEngine(scripting: scripting, clock: clock)
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10, at: 90)

        await engine.performDriftCheck()
        let position = await engine.interpolatedPosition(at: 100.1)
        XCTAssertEqual(position, 20.1, accuracy: 0.000_001)
    }

    func testOlderRefreshCannotOverwriteNewerTrackAnchor() async {
        let scripting = MockMusicScripting()
        let clock = TestClock(now: 100)
        let engine = PlaybackSyncEngine(scripting: scripting, clock: clock)
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10, at: 100)
        let newer = TrackMetadata(
            persistentID: "NEWER",
            title: "Newer Track",
            artist: "Test Artist",
            album: "Test Album",
            duration: 200
        )
        await scripting.setOnPlayerPosition {
            await engine.reanchor(track: newer, state: .playing, position: 5, at: 101)
        }

        await engine.refresh()
        let snapshot = await engine.currentSnapshot()
        XCTAssertEqual(snapshot.track?.persistentID, "NEWER")
        XCTAssertEqual(snapshot.position, 5)
    }

    func testStoppedErrorFromOlderRefreshCannotEraseNewerTrack() async {
        let scripting = MockMusicScripting()
        let engine = PlaybackSyncEngine(scripting: scripting, clock: TestClock(now: 100))
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10, at: 100)
        let newer = TrackMetadata(
            persistentID: "NEWER",
            title: "Newer Track",
            artist: "Test Artist",
            album: "Test Album",
            duration: 200
        )
        await scripting.setOnPlayerPosition {
            await engine.reanchor(track: newer, state: .playing, position: 5, at: 101)
        }
        await scripting.setPositionError(MusicBridgeError.musicNotRunning)

        await engine.refresh()
        let snapshot = await engine.currentSnapshot()
        XCTAssertEqual(snapshot.track?.persistentID, "NEWER")
        XCTAssertEqual(snapshot.state, .playing)
    }

    func testSeekReanchorsImmediately() async {
        let scripting = MockMusicScripting()
        let engine = PlaybackSyncEngine(scripting: scripting, clock: TestClock(now: 100))
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10, at: 100)
        try? await engine.seek(to: 42, at: 101)
        let position = await engine.interpolatedPosition(at: 102)
        XCTAssertEqual(position, 43, accuracy: 0.000_001)
        let sought = await scripting.lastSeek
        XCTAssertEqual(sought, 42)
    }

    func testDriftCheckDoesNotScriptWithoutPermission() async {
        let scripting = MockMusicScripting()
        await scripting.setPermission(.denied)
        let engine = PlaybackSyncEngine(scripting: scripting, clock: TestClock(now: 100))
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 10)

        await engine.performDriftCheck()

        let positionCalls = await scripting.positionCalls
        XCTAssertEqual(positionCalls, 0)
    }

    func testTransportErrorsPropagate() async {
        let scripting = MockMusicScripting()
        await scripting.setTransportError(MusicBridgeError.automationDenied)
        let engine = PlaybackSyncEngine(scripting: scripting, clock: TestClock(now: 100))

        do {
            try await engine.playPause()
            XCTFail("playPause must surface automation denial")
        } catch {
            XCTAssertEqual(error as? MusicBridgeError, .automationDenied)
        }
        do {
            try await engine.nextTrack()
            XCTFail("nextTrack must surface automation denial")
        } catch {
            XCTAssertEqual(error as? MusicBridgeError, .automationDenied)
        }
        do {
            try await engine.previousTrack()
            XCTFail("previousTrack must surface automation denial")
        } catch {
            XCTAssertEqual(error as? MusicBridgeError, .automationDenied)
        }
    }

    func testExtractArtworkDataSupportsDataDescriptorAndNSImage() {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 8,
            pixelsHigh: 8,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        let image = NSImage(size: NSSize(width: 8, height: 8))
        image.addRepresentation(rep)
        let pngData = rep.representation(using: .png, properties: [:])!
        let descriptor = NSAppleEventDescriptor(descriptorType: 0x74647461, data: pngData)

        let fromDirect = MusicScriptingClient.extractArtworkData(rawDataValue: pngData, dataValue: nil)
        XCTAssertEqual(fromDirect, pngData)

        let fromDescriptor = MusicScriptingClient.extractArtworkData(rawDataValue: descriptor, dataValue: nil)
        XCTAssertEqual(fromDescriptor, pngData)

        let invalid = Data("not-an-image".utf8)
        let fallbackToImage = MusicScriptingClient.extractArtworkData(rawDataValue: invalid, dataValue: image)
        XCTAssertNotNil(fallbackToImage)
        XCTAssertNotNil(fallbackToImage.flatMap { NSImage(data: $0) })

        XCTAssertNil(MusicScriptingClient.extractArtworkData(rawDataValue: invalid, dataValue: nil))
    }

    func testRefreshArtworkUpdatesTrackAndIgnoresStaleTrack() async {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 4,
            pixelsHigh: 4,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        let pngData = rep.representation(using: .png, properties: [:])!

        let scripting = MockMusicScripting()
        await scripting.setArtwork(pngData)
        let engine = PlaybackSyncEngine(scripting: scripting, clock: TestClock(now: 100))
        await engine.reanchor(track: .bridgeFixture, state: .playing, position: 5, at: 100)

        await engine.refreshArtwork()
        let updated = await engine.currentSnapshot()
        XCTAssertEqual(updated.track?.artworkData, pngData)

        // Switching track mid-flight must not attach old track's artwork to the new track.
        let newer = TrackMetadata(
            persistentID: "NEWER-ART",
            title: "Newer",
            artist: "Artist",
            album: "Album",
            duration: 180
        )
        let staleScripting = MockMusicScripting()
        await staleScripting.setArtwork(pngData)
        let staleEngine = PlaybackSyncEngine(scripting: staleScripting, clock: TestClock(now: 200))
        await staleScripting.setOnArtworkData {
            await staleEngine.reanchor(track: newer, state: .playing, position: 1, at: 201)
        }
        await staleEngine.reanchor(track: .bridgeFixture, state: .playing, position: 5, at: 200)

        await staleEngine.refreshArtwork()
        let afterSwitch = await staleEngine.currentSnapshot()
        XCTAssertEqual(afterSwitch.track?.persistentID, "NEWER-ART")
        XCTAssertNil(afterSwitch.track?.artworkData)
    }
}

final class PlaybackNotificationTests: XCTestCase {
    func testParsesPlayerInfoAndMillisecondsDuration() {
        let event = MusicNotificationObserver.parse(userInfo: [
            "Player State": "Playing",
            "Name": "Shibuya Nights",
            "Artist": "Test Artist",
            "Album": "Tokyo",
            "PersistentID": "TRACK-1",
            "Total Time": 183_456,
            "Player Position": 12.5
        ])
        XCTAssertEqual(event?.state, .playing)
        XCTAssertEqual(event?.track?.title, "Shibuya Nights")
        XCTAssertEqual(event?.track?.persistentID, "TRACK-1")
        XCTAssertEqual(event?.track?.duration ?? 0, 183.456, accuracy: 0.000_001)
        XCTAssertEqual(event?.position, 12.5)
    }

    func testStoppedDoesNotRequireTrackFields() {
        let event = MusicNotificationObserver.parse(userInfo: ["Player State": "Stopped"])
        XCTAssertEqual(event?.state, .stopped)
        XCTAssertNil(event?.track)
    }

    func testMalformedPlayingNotificationIsIgnored() {
        XCTAssertNil(MusicNotificationObserver.parse(userInfo: ["Player State": "Playing", "Artist": "Nobody"]))
    }

    func testCoordinatorUsesScriptedTrackInsteadOfForgedMetadata() async throws {
        let center = DistributedNotificationCenter()
        let observer = MusicNotificationObserver(center: center)
        let scripting = MockMusicScripting()
        let coordinator = MusicPlaybackCoordinator(observer: observer, scripting: scripting)
        let recorder = SnapshotRecorder()
        await coordinator.start()
        let collection = Task {
            for await snapshot in coordinator.engine.snapshots {
                await recorder.record(snapshot.track?.persistentID)
            }
        }

        for id in ["FORGED-1", "FORGED-2"] {
            center.postNotificationName(
                MusicNotificationObserver.playerInfoNotification,
                object: nil,
                userInfo: [
                    "Player State": "Playing",
                    "Name": "Forged Track",
                    "Artist": "Attacker",
                    "Album": "Untrusted",
                    "PersistentID": id,
                    "Total Time": 100_000,
                    "Player Position": 12.5
                ]
            )
        }
        try? await Task.sleep(for: .milliseconds(350))
        collection.cancel()
        await coordinator.stop()

        let ids = await recorder.ids
        XCTAssertFalse(ids.contains("FORGED-1"))
        XCTAssertFalse(ids.contains("FORGED-2"))
        XCTAssertTrue(ids.contains("TRACK-1"))
        let refreshCount = await scripting.currentTrackCalls
        XCTAssertEqual(refreshCount, 1)
    }
}

actor SnapshotRecorder {
    var ids: [String] = []
    func record(_ id: String?) {
        if let id { ids.append(id) }
    }
}

actor MockMusicScripting: MusicScripting {
    var position: TimeInterval = 0
    var state: PlaybackState = .playing
    var track: TrackMetadata? = .bridgeFixture
    var permission: PermissionStatus = .granted
    var positionCalls = 0
    var currentTrackCalls = 0
    var lastSeek: TimeInterval?
    var onPlayerPosition: (@Sendable () async -> Void)?
    var positionError: Error?
    var transportError: Error?
    var artwork: Data?
    var onArtworkData: (@Sendable () async -> Void)?

    func setPosition(_ value: TimeInterval) { position = value }
    func setOnPlayerPosition(_ action: @escaping @Sendable () async -> Void) { onPlayerPosition = action }
    func setPositionError(_ error: Error?) { positionError = error }
    func setTransportError(_ error: Error?) { transportError = error }
    func setPermission(_ value: PermissionStatus) { permission = value }
    func setArtwork(_ data: Data?) { artwork = data }
    func setOnArtworkData(_ action: @escaping @Sendable () async -> Void) { onArtworkData = action }
    func playerPosition() async throws -> TimeInterval {
        positionCalls += 1
        await onPlayerPosition?()
        if let positionError { throw positionError }
        return position
    }
    func playerState() async throws -> PlaybackState { state }
    func currentTrack() async throws -> TrackMetadata? {
        currentTrackCalls += 1
        return track
    }
    func artworkData() async throws -> Data? {
        await onArtworkData?()
        return artwork
    }
    func permissionStatus() async -> PermissionStatus { permission }
    func requestPermission() async -> PermissionStatus {
        permission = .granted
        return permission
    }
    func playPause() async throws {
        if let transportError { throw transportError }
        state = state == .playing ? .paused : .playing
    }
    func nextTrack() async throws {
        if let transportError { throw transportError }
    }
    func previousTrack() async throws {
        if let transportError { throw transportError }
    }
    func seek(to seconds: TimeInterval) async throws { position = seconds; lastSeek = seconds }
}

final class TestClock: MonotonicClock, @unchecked Sendable {
    private let lock = NSLock()
    private var value: TimeInterval

    init(now: TimeInterval) { value = now }

    func now() -> TimeInterval {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func advance(to newValue: TimeInterval) {
        lock.lock()
        value = newValue
        lock.unlock()
    }
}

extension TrackMetadata {
    static let bridgeFixture = TrackMetadata(
        persistentID: "TRACK-1",
        title: "Test Track",
        artist: "Test Artist",
        album: "Test Album",
        duration: 200
    )
}
