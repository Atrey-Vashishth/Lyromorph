import Foundation
import LyromorphCore

public struct LRCLIBProvider: LyricsProvider {
    public let id = "lrclib"
    public let priority = 100
    private let session: URLSession
    private let baseURL: URL

    public init(session: URLSession = URLSession(configuration: .ephemeral), baseURL: URL = URL(string: "https://lrclib.net")!) {
        self.session = session
        self.baseURL = baseURL
    }

    public func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics? {
        let title = Self.cleanedTitle(track.title)
        var components = URLComponents(url: baseURL.appending(path: "/api/get"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "artist_name", value: track.artist),
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "album_name", value: track.album),
            URLQueryItem(name: "duration", value: String(Int(track.duration.rounded())))
        ]
        guard let getURL = components.url else { return nil }
        let (data, response) = try await session.data(from: getURL)
        var fallbackGetRecord: LRCLIBRecord?
        if let http = response as? HTTPURLResponse, http.statusCode == 200,
           let record = try? JSONDecoder().decode(LRCLIBRecord.self, from: data) {
            if record.instrumental == true || record.hasSyncedLyrics {
                return Self.parse(record, track: track)
            }
            fallbackGetRecord = record
        }

        var search = URLComponents(url: baseURL.appending(path: "/api/search"), resolvingAgainstBaseURL: false)!
        search.queryItems = [
            URLQueryItem(name: "artist_name", value: track.artist),
            URLQueryItem(name: "track_name", value: title)
        ]
        guard let searchURL = search.url else {
            return fallbackGetRecord.map { Self.parse($0, track: track) }
        }
        let (searchData, searchResponse) = try await session.data(from: searchURL)
        guard let http = searchResponse as? HTTPURLResponse, http.statusCode == 200,
              let results = try? JSONDecoder().decode([LRCLIBRecord].self, from: searchData) else {
            return fallbackGetRecord.map { Self.parse($0, track: track) }
        }
        let best = Self.selectBestSearchResult(from: results, duration: track.duration)
        if let best, best.hasSyncedLyrics || best.instrumental == true {
            return Self.parse(best, track: track)
        }
        if let fallbackGetRecord {
            return Self.parse(fallbackGetRecord, track: track)
        }
        guard let best else { return nil }
        return Self.parse(best, track: track)
    }

    public func searchCandidates(for track: TrackMetadata) async throws -> [LyricsCandidate] {
        let title = Self.cleanedTitle(track.title)
        guard !title.isEmpty else { return [] }

        var results = try await fetchSearchResults(artist: track.artist, title: title)
        if results.isEmpty {
            let primary = Self.primaryArtist(from: track.artist)
            if !primary.isEmpty, primary.caseInsensitiveCompare(track.artist) != .orderedSame {
                results = try await fetchSearchResults(artist: primary, title: title)
            }
        }
        return Self.buildCandidates(from: results, track: track)
    }

    private func fetchSearchResults(artist: String, title: String) async throws -> [LRCLIBRecord] {
        guard var components = URLComponents(url: baseURL.appending(path: "/api/search"), resolvingAgainstBaseURL: false) else {
            return []
        }
        components.queryItems = [
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "track_name", value: title)
        ]
        guard let searchURL = components.url else { return [] }
        let (searchData, searchResponse) = try await session.data(from: searchURL)
        guard let http = searchResponse as? HTTPURLResponse, http.statusCode == 200,
              let results = try? JSONDecoder().decode([LRCLIBRecord].self, from: searchData) else {
            return []
        }
        return results
    }

    internal static func buildCandidates(from results: [LRCLIBRecord], track: TrackMetadata) -> [LyricsCandidate] {
        var seenIDs = Set<String>()
        var seenBodies = Set<String>()
        var candidates: [LyricsCandidate] = []

        for (index, record) in results.enumerated() {
            let bodyKey = (record.syncedLyrics ?? record.plainLyrics ?? (record.instrumental == true ? "__instrumental__" : ""))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if bodyKey.isEmpty && record.instrumental != true { continue }
            let id = record.id.map { "lrclib-\($0)" } ?? "lrclib-idx-\(index)"
            guard seenIDs.insert(id).inserted, seenBodies.insert(bodyKey).inserted else { continue }
            let parsed = parse(record, track: track)
            candidates.append(LyricsCandidate(
                id: id,
                title: record.trackName ?? track.title,
                artist: record.artistName ?? track.artist,
                album: record.albumName ?? track.album,
                duration: record.duration,
                quality: parsed.quality,
                providerID: "lrclib",
                lyrics: parsed
            ))
        }

        return candidates.sorted { lhs, rhs in
            let lRank = qualityRank(lhs.quality)
            let rRank = qualityRank(rhs.quality)
            if lRank != rRank { return lRank < rRank }
            return abs(lhs.duration - track.duration) < abs(rhs.duration - track.duration)
        }
    }

    private static func qualityRank(_ quality: SyncQuality) -> Int {
        switch quality {
        case .wordSynced: 0
        case .lineInterpolated: 1
        case .unsynced: 2
        case .instrumental: 3
        }
    }

    internal static func primaryArtist(from artist: String) -> String {
        let trimmed = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        let separators = [",", "&", "·", " feat. ", " ft. "]
        var earliest = trimmed.endIndex
        let lower = trimmed.lowercased()
        for sep in separators {
            if let range = lower.range(of: sep) {
                let offset = lower.distance(from: lower.startIndex, to: range.lowerBound)
                let idx = trimmed.index(trimmed.startIndex, offsetBy: offset)
                if idx < earliest { earliest = idx }
            }
        }
        return String(trimmed[..<earliest]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    internal static func selectBestSearchResult(
        from results: [LRCLIBRecord],
        duration: TimeInterval
    ) -> LRCLIBRecord? {
        guard !results.isEmpty else { return nil }
        let synced = results.filter(\.hasSyncedLyrics)
        let syncedCandidates: [LRCLIBRecord]
        if duration.isFinite, duration > 0 {
            syncedCandidates = synced.filter { abs($0.duration - duration) <= 15.0 }
        } else {
            syncedCandidates = synced
        }
        if let bestSynced = syncedCandidates.min(by: { abs($0.duration - duration) < abs($1.duration - duration) }) {
            return bestSynced
        }
        return results.min(by: { abs($0.duration - duration) < abs($1.duration - duration) })
    }

    public static func parseGetResponse(_ data: Data, track: TrackMetadata) throws -> TimedTrackLyrics {
        let record = try JSONDecoder().decode(LRCLIBRecord.self, from: data)
        return parse(record, track: track)
    }

    public static func cleanedTitle(_ title: String) -> String {
        var value = title
        let patterns = [
            #"\s*[\(\[][^\)\]]*remaster(?:ed)?[^\)\]]*[\)\]]"#,
            #"\s*[\(\[]explicit[\)\]]"#,
            #"\s+[\(\[]?(?:feat\.|featuring|with)\s+[^\)\]]+[\)\]]?$"#
        ]
        for pattern in patterns {
            value = value.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parse(_ record: LRCLIBRecord, track: TrackMetadata) -> TimedTrackLyrics {
        if record.instrumental == true {
            return TimedTrackLyrics(lines: [], quality: .instrumental, providerID: "lrclib")
        }
        if let synced = record.syncedLyrics, !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return LRCParser.parse(synced, track: track, providerID: "lrclib")
        }
        return LRCParser.parse(record.plainLyrics ?? "", track: track, providerID: "lrclib")
    }
}

internal struct LRCLIBRecord: Decodable {
    var id: Int?
    var trackName: String?
    var artistName: String?
    var albumName: String?
    var duration: TimeInterval
    var instrumental: Bool?
    var plainLyrics: String?
    var syncedLyrics: String?

    var hasSyncedLyrics: Bool {
        guard let syncedLyrics else { return false }
        return !syncedLyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
