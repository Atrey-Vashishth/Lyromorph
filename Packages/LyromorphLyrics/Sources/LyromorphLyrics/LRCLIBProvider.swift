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
        if let http = response as? HTTPURLResponse, http.statusCode == 200 {
            return try Self.parseGetResponse(data, track: track)
        }

        var search = URLComponents(url: baseURL.appending(path: "/api/search"), resolvingAgainstBaseURL: false)!
        search.queryItems = [
            URLQueryItem(name: "artist_name", value: track.artist),
            URLQueryItem(name: "track_name", value: title)
        ]
        guard let searchURL = search.url else { return nil }
        let (searchData, searchResponse) = try await session.data(from: searchURL)
        guard let http = searchResponse as? HTTPURLResponse, http.statusCode == 200 else { return nil }
        let results = try JSONDecoder().decode([LRCLIBRecord].self, from: searchData)
        let best = results.min { lhs, rhs in
            abs(lhs.duration - track.duration) < abs(rhs.duration - track.duration)
        }
        guard let best else { return nil }
        return Self.parse(best, track: track)
    }

    public static func parseGetResponse(_ data: Data, track: TrackMetadata) throws -> TimedTrackLyrics {
        let record = try JSONDecoder().decode(LRCLIBRecord.self, from: data)
        return parse(record, track: track)
    }

    public static func cleanedTitle(_ title: String) -> String {
        var value = title
        let patterns = [
            #"\s*[\(\[][^\)\]]*remaster(?:ed)?[^\)\]]*[\)\]]"#,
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

private struct LRCLIBRecord: Decodable {
    var duration: TimeInterval
    var instrumental: Bool?
    var plainLyrics: String?
    var syncedLyrics: String?
}
