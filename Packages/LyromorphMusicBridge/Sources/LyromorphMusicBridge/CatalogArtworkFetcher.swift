import AppKit
import CryptoKit
import Foundation
import LyromorphCore

public protocol ArtworkLookup: Sendable {
    func fetchArtwork(for track: TrackMetadata) async -> Data?
    func clearCache() async
}

public extension ArtworkLookup {
    func clearCache() async {}
}

internal struct CatalogTrackResult: Decodable, Equatable, Sendable {
    var trackName: String?
    var artistName: String?
    var collectionName: String?
    var trackTimeMillis: Double?
    var artworkUrl100: String?
    var artworkUrl60: String?
    var artworkUrl30: String?
}

private struct CatalogSearchResponse: Decodable {
    var results: [CatalogTrackResult]
}

/// Fetches album artwork from Apple's public zero-key iTunes Search API when
/// macOS Music.app returns `artworks.count == 0` (common for streaming `URL track` items).
public actor CatalogArtworkFetcher: ArtworkLookup {
    private static let maximumArtworkBytes = 8 * 1024 * 1024
    private static let memoryCacheLimit = 40
    private static let negativeCacheLimit = 100
    private static let requestTimeout: TimeInterval = 8

    private let session: URLSession
    private let searchBaseURL: URL
    private let cacheDirectory: URL?

    private var memoryCache: [String: Data] = [:]
    private var memoryLRU: [String] = []
    private var negativeCache: [String] = []

    public init(
        session: URLSession = URLSession(configuration: .ephemeral),
        searchBaseURL: URL = URL(string: "https://itunes.apple.com/search")!,
        cacheDirectory: URL? = nil
    ) {
        self.session = session
        self.searchBaseURL = searchBaseURL
        self.cacheDirectory = cacheDirectory
    }

    public func fetchArtwork(for track: TrackMetadata) async -> Data? {
        let trackID = track.persistentID.trimmingCharacters(in: .whitespacesAndNewlines)
        let albumKey = Self.albumCacheKey(for: track)

        if !trackID.isEmpty, let cached = readMemory(for: trackID) {
            return cached
        }
        if let albumKey, let cached = readMemory(for: albumKey) {
            if !trackID.isEmpty { storeMemory(cached, for: trackID) }
            return cached
        }
        if !trackID.isEmpty, let disk = readDisk(for: trackID) {
            storeMemory(disk, for: trackID)
            if let albumKey { storeMemory(disk, for: albumKey) }
            return disk
        }
        if let albumKey, let disk = readDisk(for: albumKey) {
            storeMemory(disk, for: albumKey)
            if !trackID.isEmpty { storeMemory(disk, for: trackID) }
            return disk
        }
        if !trackID.isEmpty, negativeCache.contains(trackID) {
            return nil
        }

        let cleanTitle = Self.cleanedTitle(track.title)
        guard !cleanTitle.isEmpty else { return nil }
        let primaryArtist = Self.primaryArtist(from: track.artist)
        let cleanAlbum = Self.cleanedAlbum(track.album)

        var bestMatch = await searchBestMatch(
            term: [cleanTitle, primaryArtist].filter { !$0.isEmpty }.joined(separator: " "),
            for: track
        )
        if bestMatch == nil,
           !cleanAlbum.isEmpty,
           Self.normalize(cleanAlbum) != Self.normalize(cleanTitle) {
            bestMatch = await searchBestMatch(
                term: "\(cleanTitle) \(cleanAlbum)",
                for: track
            )
        }

        guard let match = bestMatch else {
            if !trackID.isEmpty { recordNegative(trackID) }
            return nil
        }

        let rawURL = match.artworkUrl100 ?? match.artworkUrl60 ?? match.artworkUrl30
        guard let rawURL,
              let originalURL = Self.validatedHTTPSURL(from: rawURL) else {
            if !trackID.isEmpty { recordNegative(trackID) }
            return nil
        }

        let highResURL = Self.highResolutionArtworkURL(from: rawURL)
        var imageData: Data?
        if let highResURL, highResURL != originalURL {
            imageData = await downloadImageData(from: highResURL)
        }
        if imageData == nil {
            imageData = await downloadImageData(from: originalURL)
        }

        guard let data = imageData else {
            if !trackID.isEmpty { recordNegative(trackID) }
            return nil
        }

        if !trackID.isEmpty {
            storeMemory(data, for: trackID)
            writeDisk(data, for: trackID)
        }
        if let albumKey {
            storeMemory(data, for: albumKey)
            writeDisk(data, for: albumKey)
        }
        return data
    }

    public func clearCache() async {
        memoryCache.removeAll()
        memoryLRU.removeAll()
        negativeCache.removeAll()
        if let cacheDirectory {
            try? FileManager.default.removeItem(at: cacheDirectory)
        }
    }

    // MARK: - Search & Download

    private func searchBestMatch(term: String, for track: TrackMetadata) async -> CatalogTrackResult? {
        guard !term.isEmpty,
              var components = URLComponents(url: searchBaseURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "10")
        ]
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url, timeoutInterval: Self.requestTimeout)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(CatalogSearchResponse.self, from: data) else {
            return nil
        }
        return Self.selectBestResult(from: decoded.results, for: track)
    }

    private func downloadImageData(from url: URL) async -> Data? {
        let request = URLRequest(url: url, timeoutInterval: Self.requestTimeout)
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty,
              data.count <= Self.maximumArtworkBytes,
              NSImage(data: data) != nil else {
            return nil
        }
        return data
    }

    // MARK: - Pure Matching & URL Helpers

    internal static func selectBestResult(
        from results: [CatalogTrackResult],
        for track: TrackMetadata
    ) -> CatalogTrackResult? {
        let targetTitle = normalize(cleanedTitle(track.title))
        guard !targetTitle.isEmpty else { return nil }
        let rawTargetTitle = normalize(track.title)
        let targetArtist = normalize(track.artist)
        let targetPrimaryArtist = normalize(primaryArtist(from: track.artist))
        let targetArtistTokens = tokenSet(targetArtist)
        let rawAlbum = track.album.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasAlbum = !rawAlbum.isEmpty && rawAlbum.caseInsensitiveCompare("Unknown Album") != .orderedSame
        let targetAlbum = hasAlbum ? normalize(rawAlbum) : ""
        let targetAlbumStripped = hasAlbum ? normalize(cleanedAlbum(rawAlbum)) : ""

        let variantKeywords = ["instrumental", "karaoke", "remix", "sped up", "slowed", "live"]

        var bestResult: CatalogTrackResult?
        var bestScore = Int.min

        for candidate in results {
            guard let candidateTitleRaw = candidate.trackName else { continue }
            let candidateTitle = normalize(cleanedTitle(candidateTitleRaw))
            let rawCandidateTitle = normalize(candidateTitleRaw)
            guard !candidateTitle.isEmpty else { continue }

            var score = 0
            var titleScore = 0
            if candidateTitle == targetTitle || rawCandidateTitle == rawTargetTitle {
                titleScore = 50
            } else if candidateTitle.contains(targetTitle) || targetTitle.contains(candidateTitle) {
                titleScore = 25
            }
            guard titleScore > 0 else { continue }
            score += titleScore

            for keyword in variantKeywords {
                if rawCandidateTitle.contains(keyword) && !rawTargetTitle.contains(keyword) {
                    score -= 30
                    break
                }
            }

            if let candidateArtistRaw = candidate.artistName {
                let candidateArtist = normalize(candidateArtistRaw)
                if !targetArtist.isEmpty && candidateArtist == targetArtist {
                    score += 40
                } else if !targetPrimaryArtist.isEmpty && candidateArtist.contains(targetPrimaryArtist) {
                    score += 28
                } else if !targetArtistTokens.isEmpty {
                    let candidateTokens = tokenSet(candidateArtist)
                    let overlap = targetArtistTokens.intersection(candidateTokens).count
                    if Double(overlap) / Double(targetArtistTokens.count) >= 0.5 {
                        score += 15
                    }
                }
            }

            if hasAlbum, let candidateAlbumRaw = candidate.collectionName {
                let candidateAlbum = normalize(candidateAlbumRaw)
                let candidateAlbumStripped = normalize(cleanedAlbum(candidateAlbumRaw))
                if !targetAlbum.isEmpty && candidateAlbum == targetAlbum {
                    score += 35
                } else if !targetAlbumStripped.isEmpty && candidateAlbumStripped == targetAlbumStripped {
                    score += 22
                } else if !targetAlbumStripped.isEmpty &&
                            (candidateAlbum.contains(targetAlbumStripped) || targetAlbum.contains(candidateAlbumStripped)) {
                    score += 10
                }
            }

            if track.duration > 0, let millis = candidate.trackTimeMillis, millis > 0 {
                let diff = abs(millis / 1_000.0 - track.duration)
                if diff <= 3 {
                    score += 20
                } else if diff <= 10 {
                    score += 10
                } else if diff > 30 {
                    score -= 15
                }
            }

            if score > bestScore {
                bestScore = score
                bestResult = candidate
            }
        }

        return bestScore >= 50 ? bestResult : nil
    }

    internal static func highResolutionArtworkURL(from rawURL: String) -> URL? {
        guard validatedHTTPSURL(from: rawURL) != nil else { return nil }
        let upgraded = rawURL.replacingOccurrences(
            of: #"/\d+x\d+bb\."#,
            with: "/600x600bb.",
            options: .regularExpression
        )
        return validatedHTTPSURL(from: upgraded)
    }

    private static func validatedHTTPSURL(from rawURL: String) -> URL? {
        guard let url = URL(string: rawURL),
              url.scheme?.lowercased() == "https",
              url.host != nil else {
            return nil
        }
        return url
    }

    internal static func cleanedTitle(_ title: String) -> String {
        var value = title
        let patterns = [
            #"\s*[\(\[][^\)\]]*remaster(?:ed)?[^\)\]]*[\)\]]"#,
            #"\s*[\(\[]explicit[\)\]]"#,
            #"\s*[\(\[](?:feat\.?|ft\.?|featuring)\s+[^\)\]]+[\)\]]"#,
            #"\s+(?:feat\.?|ft\.?|featuring)\s+.+$"#
        ]
        for pattern in patterns {
            value = value.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    internal static func cleanedAlbum(_ album: String) -> String {
        let trimmed = album.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.caseInsensitiveCompare("Unknown Album") != .orderedSame else { return "" }
        var value = trimmed
        let patterns = [
            #"\s*-\s*(?:single|ep)$"#,
            #"\s*[\(\[](?:deluxe|expanded|special|anniversary|remaster(?:ed)?|explicit)[^\)\]]*[\)\]]$"#
        ]
        for pattern in patterns {
            value = value.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    internal static func primaryArtist(from artist: String) -> String {
        let trimmed = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.caseInsensitiveCompare("Unknown Artist") != .orderedSame else { return "" }
        let separators = [",", "&", "·", " feat. ", " feat ", " ft. ", " ft "]
        var earliest = trimmed.endIndex
        let lower = trimmed.lowercased()
        for sep in separators {
            if let range = lower.range(of: sep) {
                let offset = lower.distance(from: lower.startIndex, to: range.lowerBound)
                let candidate = trimmed.index(trimmed.startIndex, offsetBy: offset)
                if candidate < earliest {
                    earliest = candidate
                }
            }
        }
        return String(trimmed[..<earliest]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalize(_ text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let scalars = folded.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(scalars)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    private static func tokenSet(_ normalized: String) -> Set<String> {
        Set(normalized.split(separator: " ").map(String.init).filter { $0.count > 1 })
    }

    private static func albumCacheKey(for track: TrackMetadata) -> String? {
        let cleanAlbum = normalize(cleanedAlbum(track.album))
        let artist = normalize(primaryArtist(from: track.artist))
        guard !cleanAlbum.isEmpty, !artist.isEmpty else { return nil }
        return "album::\(artist)|\(cleanAlbum)"
    }

    // MARK: - Memory & Disk Cache

    private func readMemory(for key: String) -> Data? {
        guard let data = memoryCache[key] else { return nil }
        memoryLRU.removeAll { $0 == key }
        memoryLRU.append(key)
        return data
    }

    private func storeMemory(_ data: Data, for key: String) {
        memoryCache[key] = data
        memoryLRU.removeAll { $0 == key }
        memoryLRU.append(key)
        while memoryLRU.count > Self.memoryCacheLimit {
            let evicted = memoryLRU.removeFirst()
            memoryCache.removeValue(forKey: evicted)
        }
    }

    private func recordNegative(_ key: String) {
        negativeCache.removeAll { $0 == key }
        negativeCache.append(key)
        while negativeCache.count > Self.negativeCacheLimit {
            negativeCache.removeFirst()
        }
    }

    private func cacheFileURL(for key: String) -> URL? {
        guard let cacheDirectory else { return nil }
        let digest = SHA256.hash(data: Data(key.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return cacheDirectory.appending(path: "\(hex).img")
    }

    private func readDisk(for key: String) -> Data? {
        guard let url = cacheFileURL(for: key),
              let data = try? Data(contentsOf: url),
              !data.isEmpty,
              data.count <= Self.maximumArtworkBytes,
              NSImage(data: data) != nil else {
            return nil
        }
        return data
    }

    private func writeDisk(_ data: Data, for key: String) {
        guard let cacheDirectory, let url = cacheFileURL(for: key) else { return }
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
