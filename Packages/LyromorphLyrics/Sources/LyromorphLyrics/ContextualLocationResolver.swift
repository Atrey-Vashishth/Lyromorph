import Foundation
import MapKit
import NaturalLanguage
import LyromorphCore

public enum ContextualLocationExtractor {
    public static func placeCandidate(in text: String) -> String? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation, .joinNames]
        var candidate: String?
        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .nameType,
            options: options
        ) { tag, range in
            guard tag == .placeName else { return true }
            let raw = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard raw.count >= 3 else { return true }
            candidate = raw
            return false
        }
        return candidate
    }

    public static func expressiveSymbol(in text: String) -> String? {
        let words = Set(
            text.lowercased()
                .split { !$0.isLetter }
                .map(String.init)
        )
        let rules: [(keywords: [String], symbol: String)] = [
            (["rain", "storm", "thunder"], "cloud.rain"),
            (["night", "moon", "midnight", "stars", "starlight"], "moon.stars"),
            (["fire", "flame", "burn"], "flame"),
            (["heart", "love", "darling"], "heart"),
            (["plane", "fly", "flight", "airport"], "airplane"),
            (["spark", "sparkle", "glow", "shine"], "sparkles"),
            (["song", "music", "melody", "sing"], "music.note")
        ]
        for rule in rules {
            if rule.keywords.contains(where: { words.contains($0) }) {
                return rule.symbol
            }
        }
        return nil
    }
}

public actor ContextualLocationSearchService {
    public typealias Searcher = @Sendable (String) async throws -> LandmarkCue?

    public let isEnabled: Bool
    private let maxCacheEntries: Int
    private let maxQueriesPerTrack: Int
    private let minInterval: TimeInterval
    private let searcher: Searcher

    private var cache: [String: LandmarkCue] = [:]
    private var cacheOrder: [String] = []
    private var activeTrackID: String?
    private var queriesThisTrack = 0
    private var nextAllowedQueryAt: Date = .distantPast

    public init(
        isEnabled: Bool,
        maxCacheEntries: Int = 32,
        maxQueriesPerTrack: Int = 4,
        minInterval: TimeInterval = 0.25,
        searcher: @escaping Searcher = ContextualLocationSearchService.mapKitSearch
    ) {
        self.isEnabled = isEnabled
        self.maxCacheEntries = max(1, maxCacheEntries)
        self.maxQueriesPerTrack = max(1, maxQueriesPerTrack)
        self.minInterval = max(0, minInterval)
        self.searcher = searcher
    }

    public func lookup(placeName: String, trackID: String) async -> LandmarkCue? {
        guard isEnabled, !Task.isCancelled else { return nil }
        let normalized = placeName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }
        let key = normalized.lowercased()

        if activeTrackID != trackID {
            activeTrackID = trackID
            queriesThisTrack = 0
        }

        while true {
            guard !Task.isCancelled, activeTrackID == trackID else { return nil }

            if let cached = cache[key] {
                touchLRU(key)
                return cached
            }

            guard queriesThisTrack < maxQueriesPerTrack else { return nil }

            let now = Date()
            if minInterval > 0, now < nextAllowedQueryAt {
                let waitNanos = UInt64(nextAllowedQueryAt.timeIntervalSince(now) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: waitNanos)
                continue
            }

            queriesThisTrack += 1
            nextAllowedQueryAt = now.addingTimeInterval(minInterval)
            break
        }

        guard let cue = try? await searcher(normalized), !Task.isCancelled else {
            return nil
        }

        storeLRU(cue, for: key)
        return cue
    }

    private func touchLRU(_ key: String) {
        cacheOrder.removeAll { $0 == key }
        cacheOrder.append(key)
    }

    private func storeLRU(_ cue: LandmarkCue, for key: String) {
        cache[key] = cue
        touchLRU(key)
        while cacheOrder.count > maxCacheEntries {
            let evicted = cacheOrder.removeFirst()
            cache.removeValue(forKey: evicted)
        }
    }

    public static func mapKitSearch(placeName: String) async throws -> LandmarkCue? {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = placeName
        request.resultTypes = [.pointOfInterest, .address]
        let response = try await MKLocalSearch(request: request).start()
        guard let item = response.mapItems.first else { return nil }
        let coord = item.placemark.coordinate
        return LandmarkCue(
            name: item.name ?? placeName,
            coordinate: LandmarkCoordinate(latitude: coord.latitude, longitude: coord.longitude),
            altitude: 1_200,
            pitch: 50
        )
    }
}
