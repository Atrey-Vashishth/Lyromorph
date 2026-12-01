import CryptoKit
import Foundation
import LyromorphCore

public enum TrackCacheKey {
    public static func make(for track: TrackMetadata) -> String {
        let value = [normalize(track.artist), normalize(track.title), String(Int(track.duration.rounded()))]
            .joined(separator: "\u{1F}")
        return SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func normalize(_ value: String) -> String {
        let folded = value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let scalars = folded.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) || CharacterSet.whitespaces.contains(scalar) ? Character(scalar) : " "
        }
        return String(scalars).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

public actor DiskTrackCacheStore: TrackCacheStore {
    private let directory: URL
    private let memoryLimit = 25
    private var memory: [String: CachedTrackData] = [:]
    private var lru: [String] = []
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(directory: URL? = nil, legacyDirectory: URL? = nil) {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let currentDirectory = directory ?? root.appending(path: "Lyromorph/Cache", directoryHint: .isDirectory)
        self.directory = currentDirectory
        let legacyDirectory = legacyDirectory ?? root.appending(path: "Lumina/Cache", directoryHint: .isDirectory)
        let migrationMarker = currentDirectory.deletingLastPathComponent().appending(path: ".legacy-cache-migration-resolved")
        if !FileManager.default.fileExists(atPath: migrationMarker.path) {
            var migrationResolved = true
            if !FileManager.default.fileExists(atPath: currentDirectory.path),
               FileManager.default.fileExists(atPath: legacyDirectory.path) {
                do {
                    try FileManager.default.createDirectory(at: currentDirectory.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try FileManager.default.copyItem(at: legacyDirectory, to: currentDirectory)
                } catch {
                    migrationResolved = false
                }
            }
            if migrationResolved {
                try? FileManager.default.createDirectory(at: migrationMarker.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? Data().write(to: migrationMarker)
            }
        }
        removeTemporaryFiles()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        decoder.dateDecodingStrategy = .iso8601
    }

    public func load(for track: TrackMetadata) throws -> CachedTrackData? {
        let key = TrackCacheKey.make(for: track)
        if let cached = memory[key] {
            touch(key)
            return cached
        }
        let file = directory.appending(path: "\(key).json")
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        do {
            let decoded = try decoder.decode(CachedTrackData.self, from: Data(contentsOf: file))
            guard decoded.schemaVersion == CachedTrackData.currentSchemaVersion else { return nil }
            insert(decoded, for: key)
            return decoded
        } catch {
            return nil
        }
    }

    public func save(_ data: CachedTrackData, for track: TrackMetadata) throws {
        let key = TrackCacheKey.make(for: track)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: "\(key).json")
        let temporary = directory.appending(path: ".\(key).\(UUID().uuidString).tmp")
        let encoded = try encoder.encode(data)
        try encoded.write(to: temporary, options: .atomic)
        do {
            if FileManager.default.fileExists(atPath: file.path) {
                _ = try FileManager.default.replaceItemAt(file, withItemAt: temporary)
            } else {
                try FileManager.default.moveItem(at: temporary, to: file)
            }
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            throw error
        }
        insert(data, for: key)
    }

    public func clear() throws {
        memory.removeAll()
        lru.removeAll()
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "json" || file.pathExtension == "tmp" {
            try FileManager.default.removeItem(at: file)
        }
    }

    private nonisolated func removeTemporaryFiles() {
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return }
        for file in files where file.pathExtension == "tmp" {
            try? FileManager.default.removeItem(at: file)
        }
    }

    internal var inMemoryCountForTesting: Int { memory.count }

    internal func containsInMemoryForTesting(_ track: TrackMetadata) -> Bool {
        memory[TrackCacheKey.make(for: track)] != nil
    }

    internal func removeMemoryForTesting() {
        memory.removeAll()
        lru.removeAll()
    }

    private func insert(_ data: CachedTrackData, for key: String) {
        memory[key] = data
        touch(key)
        while lru.count > memoryLimit, let oldest = lru.first {
            lru.removeFirst()
            memory.removeValue(forKey: oldest)
        }
    }

    private func touch(_ key: String) {
        lru.removeAll { $0 == key }
        lru.append(key)
    }
}
