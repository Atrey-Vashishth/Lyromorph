import Foundation

public enum SyncQuality: String, Codable, Hashable, Sendable {
    case wordSynced
    case lineInterpolated
    case unsynced
    case instrumental
}

public struct TimedWord: Codable, Hashable, Sendable {
    public var text: String
    public var start: TimeInterval
    public var end: TimeInterval

    public init(text: String, start: TimeInterval, end: TimeInterval) {
        self.text = text
        let safeStart = start.isFinite ? max(0, start) : 0
        self.start = safeStart
        self.end = end.isFinite ? max(safeStart, end) : safeStart
    }

    public var isValid: Bool {
        start.isFinite && end.isFinite && start >= 0 && end >= start
    }
}

public struct TimedLine: Codable, Hashable, Sendable {
    public var words: [TimedWord]
    public var start: TimeInterval
    public var end: TimeInterval

    public init(words: [TimedWord], start: TimeInterval? = nil, end: TimeInterval? = nil) {
        self.words = words.sorted { lhs, rhs in
            lhs.start == rhs.start ? lhs.end < rhs.end : lhs.start < rhs.start
        }
        let firstStart = self.words.first?.start ?? 0
        let lastEnd = self.words.last?.end ?? firstStart
        let proposedStart = start ?? firstStart
        let proposedEnd = end ?? lastEnd
        self.start = proposedStart.isFinite ? max(0, min(proposedStart, firstStart)) : firstStart
        self.end = proposedEnd.isFinite ? max(lastEnd, proposedEnd, self.start) : max(lastEnd, self.start)
    }

    public var text: String { words.map(\.text).joined(separator: " ") }

    public var isValid: Bool {
        start.isFinite && end.isFinite && start >= 0 && end >= start &&
            words.allSatisfy(\.isValid) &&
            zip(words, words.dropFirst()).allSatisfy { $0.start <= $1.start }
    }
}

public struct TimedTrackLyrics: Codable, Hashable, Sendable {
    public var lines: [TimedLine]
    public var quality: SyncQuality
    public var providerID: String

    public init(lines: [TimedLine], quality: SyncQuality, providerID: String) {
        self.lines = lines.sorted { $0.start < $1.start }
        self.quality = quality
        self.providerID = providerID
    }

    public func shifted(by offset: TimeInterval) -> TimedTrackLyrics {
        guard offset.isFinite, offset != 0 else { return self }
        let shiftedLines = lines.map { line in
            let shiftedWords = line.words.map { word in
                TimedWord(
                    text: word.text,
                    start: max(0, word.start + offset),
                    end: max(0, word.end + offset)
                )
            }
            return TimedLine(
                words: shiftedWords,
                start: max(0, line.start + offset),
                end: max(0, line.end + offset)
            )
        }
        return TimedTrackLyrics(lines: shiftedLines, quality: quality, providerID: providerID)
    }
}

public struct LandmarkCoordinate: Codable, Hashable, Sendable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    public var isValid: Bool {
        latitude.isFinite && longitude.isFinite &&
            (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }
}

public struct LandmarkCue: Codable, Hashable, Sendable {
    public var name: String
    public var coordinate: LandmarkCoordinate
    public var altitude: Double
    public var pitch: Double
    public var heading: Double

    public init(
        name: String,
        coordinate: LandmarkCoordinate,
        altitude: Double = 900,
        pitch: Double = 48,
        heading: Double = 0
    ) {
        self.name = name
        self.coordinate = coordinate
        self.altitude = altitude.isFinite ? max(100, altitude) : 900
        self.pitch = pitch.isFinite ? min(80, max(0, pitch)) : 48
        self.heading = heading.isFinite ? heading : 0
    }
}

public struct EnrichedCue: Codable, Hashable, Sendable {
    public var lineIndex: Int
    public var wordIndex: Int?
    public var emoji: String?
    public var landmark: LandmarkCue?

    public init(
        lineIndex: Int,
        wordIndex: Int? = nil,
        emoji: String? = nil,
        landmark: LandmarkCue? = nil
    ) {
        self.lineIndex = lineIndex
        self.wordIndex = wordIndex
        self.emoji = emoji
        self.landmark = landmark
    }
}

public struct TrackEnrichment: Codable, Hashable, Sendable {
    public var cues: [EnrichedCue]
    public var providerID: String

    public init(cues: [EnrichedCue], providerID: String) {
        self.cues = cues
        self.providerID = providerID
    }
}

public struct CachedTrackData: Codable, Hashable, Sendable {
    public static let currentSchemaVersion = 1
    public static let timingOffsetRange: ClosedRange<TimeInterval> = -2.0...2.0
    public static let timingOffsetStep: TimeInterval = 0.05

    public static func clampTimingOffset(_ value: TimeInterval) -> TimeInterval {
        guard value.isFinite else { return 0 }
        return min(timingOffsetRange.upperBound, max(timingOffsetRange.lowerBound, value))
    }

    public var schemaVersion: Int
    public var cachedAt: Date
    public var lyrics: TimedTrackLyrics
    public var enrichment: TrackEnrichment
    public var lyricTimingOffset: TimeInterval

    public init(
        schemaVersion: Int = CachedTrackData.currentSchemaVersion,
        cachedAt: Date = Date(),
        lyrics: TimedTrackLyrics,
        enrichment: TrackEnrichment,
        lyricTimingOffset: TimeInterval = 0
    ) {
        self.schemaVersion = schemaVersion
        self.cachedAt = cachedAt
        self.lyrics = lyrics
        self.enrichment = enrichment
        self.lyricTimingOffset = Self.clampTimingOffset(lyricTimingOffset)
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case cachedAt
        case lyrics
        case enrichment
        case lyricTimingOffset
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            schemaVersion: try container.decode(Int.self, forKey: .schemaVersion),
            cachedAt: try container.decode(Date.self, forKey: .cachedAt),
            lyrics: try container.decode(TimedTrackLyrics.self, forKey: .lyrics),
            enrichment: try container.decode(TrackEnrichment.self, forKey: .enrichment),
            lyricTimingOffset: try container.decodeIfPresent(TimeInterval.self, forKey: .lyricTimingOffset) ?? 0
        )
    }
}
