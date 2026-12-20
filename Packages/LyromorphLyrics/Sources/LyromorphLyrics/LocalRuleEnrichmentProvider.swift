import Foundation
import LyromorphCore
import NaturalLanguage

public struct LocalRuleEnrichmentProvider: EnrichmentProvider {
    public let id = "local-rules"
    private let contextualSearch: ContextualLocationSearchService?

    public init(contextualSearch: ContextualLocationSearchService? = nil) {
        self.contextualSearch = contextualSearch
    }

    public func enrich(track: TrackMetadata, lyrics: TimedTrackLyrics) async throws -> TrackEnrichment {
        var cues: [EnrichedCue] = []
        for (lineIndex, line) in lyrics.lines.enumerated() {
            var emojiCount = 0
            var usedEmoji: Set<String> = []
            for (wordIndex, word) in line.words.enumerated() {
                let key = normalize(word.text)
                guard let emoji = Self.emoji[key], !usedEmoji.contains(emoji), emojiCount < 2 else { continue }
                cues.append(EnrichedCue(lineIndex: lineIndex, wordIndex: wordIndex, emoji: emoji))
                usedEmoji.insert(emoji)
                emojiCount += 1
            }
            if let landmark = landmark(in: line.text) {
                cues.append(EnrichedCue(lineIndex: lineIndex, landmark: landmark))
            } else if let contextualSearch,
                      contextualSearch.isEnabled,
                      let placeCandidate = ContextualLocationExtractor.placeCandidate(in: line.text),
                      let found = await contextualSearch.lookup(placeName: placeCandidate, trackID: track.persistentID) {
                cues.append(EnrichedCue(lineIndex: lineIndex, landmark: found))
            }
        }

        if lyrics.quality == .instrumental || cues.isEmpty && lyrics.lines.isEmpty {
            let landmark = settingLandmark(for: track)
            cues.append(EnrichedCue(lineIndex: 0, landmark: landmark))
        }
        return TrackEnrichment(cues: cues, providerID: id)
    }

    private func landmark(in text: String) -> LandmarkCue? {
        let lower = text.lowercased()
        for entry in Self.landmarks where entry.aliases.contains(where: { lower.contains($0) }) {
            return entry.cue
        }
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        let options: NLTagger.Options = [.omitWhitespace, .omitPunctuation, .joinNames]
        var found: LandmarkCue?
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .nameType, options: options) { tag, range in
            guard tag == .placeName else { return true }
            let place = String(text[range]).lowercased()
            if let entry = Self.landmarks.first(where: { $0.aliases.contains(place) }) {
                found = entry.cue
                return false
            }
            return true
        }
        return found
    }

    private func settingLandmark(for track: TrackMetadata) -> LandmarkCue {
        let value = "\(track.title) \(track.artist)".lowercased()
        if value.contains("night") || value.contains("star") { return Self.landmarks.first { $0.cue.name == "Griffith Observatory" }!.cue }
        if value.contains("tokyo") || value.contains("city") { return Self.landmarks.first { $0.cue.name == "Shibuya Crossing" }!.cue }
        return Self.landmarks.first { $0.cue.name == "Big Sur" }!.cue
    }

    private func normalize(_ word: String) -> String {
        var value = word.lowercased().unicodeScalars.filter { CharacterSet.letters.contains($0) }.map(String.init).joined()
        for suffix in ["ing", "ed", "es", "s"] where value.count > suffix.count + 3 {
            if value.hasSuffix(suffix) {
                value.removeLast(suffix.count)
                break
            }
        }
        return value
    }

    private static let emoji: [String: String] = [
        "car": "🚗", "driv": "🚗", "drive": "🚗", "heart": "💔", "broken": "💔",
        "fire": "🔥", "burn": "🔥", "night": "🌙", "moon": "🌙", "rain": "🌧️",
        "phone": "📱", "call": "📱", "city": "🌆", "plane": "✈️", "fly": "✈️",
        "love": "❤️", "star": "⭐", "sun": "☀️", "ocean": "🌊", "sea": "🌊",
        "home": "🏠", "dance": "💃", "dream": "💭", "lonely": "🥀",
        "happy": "😊", "smile": "😊", "sad": "😢", "cry": "😢"
    ]

    private static let landmarks: [(aliases: [String], cue: LandmarkCue)] = [
        (["tokyo", "shibuya", "shibuya crossing"], LandmarkCue(name: "Shibuya Crossing", coordinate: LandmarkCoordinate(latitude: 35.6595, longitude: 139.7005), altitude: 850, pitch: 52)),
        (["london", "piccadilly", "piccadilly circus"], LandmarkCue(name: "Piccadilly Circus", coordinate: LandmarkCoordinate(latitude: 51.5099, longitude: -0.1342), altitude: 900, pitch: 50)),
        (["cupertino", "apple park"], LandmarkCue(name: "Apple Park", coordinate: LandmarkCoordinate(latitude: 37.3346, longitude: -122.0090), altitude: 1_250, pitch: 55)),
        (["new york", "new york city", "nyc", "times square"], LandmarkCue(name: "Times Square", coordinate: LandmarkCoordinate(latitude: 40.7580, longitude: -73.9855), altitude: 900, pitch: 52)),
        (["paris", "eiffel", "eiffel tower"], LandmarkCue(name: "Eiffel Tower", coordinate: LandmarkCoordinate(latitude: 48.8584, longitude: 2.2945), altitude: 1_100, pitch: 48)),
        (["los angeles", "griffith", "griffith observatory"], LandmarkCue(name: "Griffith Observatory", coordinate: LandmarkCoordinate(latitude: 34.1184, longitude: -118.3004), altitude: 1_300, pitch: 50)),
        (["big sur", "pacific coast"], LandmarkCue(name: "Big Sur", coordinate: LandmarkCoordinate(latitude: 36.2704, longitude: -121.8081), altitude: 1_600, pitch: 48)),
        (["san francisco", "golden gate"], LandmarkCue(name: "Golden Gate Bridge", coordinate: LandmarkCoordinate(latitude: 37.8199, longitude: -122.4783), altitude: 1_500, pitch: 50)),
        (["berlin", "brandenburg"], LandmarkCue(name: "Brandenburg Gate", coordinate: LandmarkCoordinate(latitude: 52.5163, longitude: 13.3777), altitude: 900, pitch: 48)),
        (["sydney", "opera house"], LandmarkCue(name: "Sydney Opera House", coordinate: LandmarkCoordinate(latitude: -33.8568, longitude: 151.2153), altitude: 1_200, pitch: 52))
    ]
}
