import XCTest
@testable import LyromorphLyrics
import LyromorphCore

final class TrackCacheStoreTests: XCTestCase {
    func testDeterministicHashNormalizesMetadata() {
        let first = TrackMetadata(persistentID: "1", title: "  Héllo, World! ", artist: " ARTIST ", album: "A", duration: 100.49)
        let second = TrackMetadata(persistentID: "2", title: "hello world", artist: "artist", album: "B", duration: 100.2)
        XCTAssertEqual(TrackCacheKey.make(for: first), TrackCacheKey.make(for: second))
        XCTAssertEqual(TrackCacheKey.make(for: first).count, 64)
    }

    func testAtomicJSONRoundTripAndSchemaRejection() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacy = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let store = DiskTrackCacheStore(directory: directory, legacyDirectory: legacy)
        let data = CachedTrackData.lyricsFixture
        try await store.save(data, for: .lyricsFixture)
        let loaded = try await store.load(for: .lyricsFixture)
        XCTAssertEqual(loaded, data)

        let file = directory.appending(path: "\(TrackCacheKey.make(for: .lyricsFixture)).json")
        let invalid = try JSONSerialization.data(withJSONObject: ["schemaVersion": 999])
        try invalid.write(to: file)
        await store.removeMemoryForTesting()
        let rejected = try await store.load(for: .lyricsFixture)
        XCTAssertNil(rejected)
        try? FileManager.default.removeItem(at: directory)
    }

    func testMissingCacheReturnsNilWithoutCreatingDirectory() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacy = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let store = DiskTrackCacheStore(directory: directory, legacyDirectory: legacy)

        let loaded = try await store.load(for: .lyricsFixture)

        XCTAssertNil(loaded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    func testDeletingCurrentCacheDoesNotRestoreDeletedData() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacy = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let store = DiskTrackCacheStore(directory: directory, legacyDirectory: legacy)
        try await store.save(.lyricsFixture, for: .lyricsFixture)

        try FileManager.default.removeItem(at: directory)
        let storeAfterReset = DiskTrackCacheStore(directory: directory, legacyDirectory: legacy)
        let restored = try await storeAfterReset.load(for: .lyricsFixture)

        XCTAssertNil(restored)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    func testLegacyCacheDirectoryMigratesToLyromorph() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let legacy = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let current = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacyStore = DiskTrackCacheStore(directory: legacy, legacyDirectory: root.appending(path: "UnusedLegacy/Cache"))
        try await legacyStore.save(.lyricsFixture, for: .lyricsFixture)

        let currentStore = DiskTrackCacheStore(directory: current, legacyDirectory: legacy)
        let loaded = try await currentStore.load(for: .lyricsFixture)
        XCTAssertEqual(loaded, .lyricsFixture)
        XCTAssertTrue(FileManager.default.fileExists(atPath: current.path))
    }

    func testDeletingCurrentCacheDoesNotRecopyLegacyAfterMigration() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let legacy = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let current = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacyStore = DiskTrackCacheStore(directory: legacy, legacyDirectory: root.appending(path: "UnusedLegacy/Cache"))
        try await legacyStore.save(.lyricsFixture, for: .lyricsFixture)

        let migratingStore = DiskTrackCacheStore(directory: current, legacyDirectory: legacy)
        let migrated = try await migratingStore.load(for: .lyricsFixture)
        XCTAssertEqual(migrated, .lyricsFixture)

        try FileManager.default.removeItem(at: current)
        let storeAfterReset = DiskTrackCacheStore(directory: current, legacyDirectory: legacy)
        let restored = try await storeAfterReset.load(for: .lyricsFixture)
        XCTAssertNil(restored)
        XCTAssertFalse(FileManager.default.fileExists(atPath: current.path))
    }

    func testInitializationRemovesStaleTemporaryFiles() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let current = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacy = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: current, withIntermediateDirectories: true)
        let temporary = current.appending(path: ".stale.tmp")
        let json = current.appending(path: "keep.json")
        let other = current.appending(path: "keep.txt")
        try Data("stale".utf8).write(to: temporary)
        try Data("json".utf8).write(to: json)
        try Data("other".utf8).write(to: other)

        _ = DiskTrackCacheStore(directory: current, legacyDirectory: legacy)

        XCTAssertFalse(FileManager.default.fileExists(atPath: temporary.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: json.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: other.path))
    }

    func testClearRemovesJSONAndTemporaryFiles() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let current = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacy = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let store = DiskTrackCacheStore(directory: current, legacyDirectory: legacy)
        try await store.save(.lyricsFixture, for: .lyricsFixture)
        let temporary = current.appending(path: ".interrupted.tmp")
        try Data("partial".utf8).write(to: temporary)

        try await store.clear()

        let files = try FileManager.default.contentsOfDirectory(at: current, includingPropertiesForKeys: nil)
        XCTAssertTrue(files.isEmpty)
    }

    func testMemoryLRUEvictsAfter25Tracks() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        let legacy = root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let store = DiskTrackCacheStore(directory: directory, legacyDirectory: legacy)
        for index in 0..<26 {
            var track = TrackMetadata.lyricsFixture
            track.persistentID = "\(index)"
            track.title = "Track \(index)"
            try await store.save(.lyricsFixture, for: track)
        }
        let count = await store.inMemoryCountForTesting
        XCTAssertEqual(count, 25)
        var first = TrackMetadata.lyricsFixture
        first.persistentID = "0"
        first.title = "Track 0"
        let containsFirst = await store.containsInMemoryForTesting(first)
        XCTAssertFalse(containsFirst)
        try? FileManager.default.removeItem(at: directory)
    }
}

extension TrackMetadata {
    static let lyricsFixture = TrackMetadata(
        persistentID: "LYRICS-1",
        title: "Night Drive",
        artist: "Test Artist",
        album: "Test Album",
        duration: 180
    )
}

extension CachedTrackData {
    static let lyricsFixture = CachedTrackData(
        cachedAt: Date(timeIntervalSince1970: 1_700_000_000),
        lyrics: TimedTrackLyrics(
            lines: [TimedLine(words: [TimedWord(text: "night", start: 0, end: 1)])],
            quality: .wordSynced,
            providerID: "fixture"
        ),
        enrichment: TrackEnrichment(cues: [], providerID: "fixture")
    )
}
