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
    var duration: TimeInterval
    var instrumental: Bool?
    var plainLyrics: String?
    var syncedLyrics: String?

    var hasSyncedLyrics: Bool {
        guard let syncedLyrics else { return false }
        return !syncedLyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
