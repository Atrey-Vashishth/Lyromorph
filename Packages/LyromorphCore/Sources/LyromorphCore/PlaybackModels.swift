import Foundation

public enum PlaybackState: String, Codable, Hashable, Sendable {
    case playing
    case paused
    case stopped
}

public struct TrackMetadata: Codable, Hashable, Sendable {
    public var persistentID: String
    public var title: String
    public var artist: String
    public var album: String
    public var duration: TimeInterval
    public var artworkData: Data?
    public var isFavorited: Bool

    public init(
        persistentID: String,
        title: String,
        artist: String,
        album: String,
        duration: TimeInterval,
        artworkData: Data? = nil,
        isFavorited: Bool = false
    ) {
        self.persistentID = persistentID
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration.isFinite ? max(0, duration) : 0
        self.artworkData = artworkData
        self.isFavorited = isFavorited
    }

    private enum CodingKeys: String, CodingKey {
        case persistentID
        case title
        case artist
        case album
        case duration
        case artworkData
        case isFavorited
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        persistentID = try container.decode(String.self, forKey: .persistentID)
        title = try container.decode(String.self, forKey: .title)
        artist = try container.decode(String.self, forKey: .artist)
        album = try container.decode(String.self, forKey: .album)
        duration = try container.decode(TimeInterval.self, forKey: .duration)
        artworkData = try container.decodeIfPresent(Data.self, forKey: .artworkData)
        isFavorited = try container.decodeIfPresent(Bool.self, forKey: .isFavorited) ?? false
    }
}

public struct PlaybackSnapshot: Codable, Hashable, Sendable {
    public var track: TrackMetadata?
    public var state: PlaybackState
    public var position: TimeInterval
    public var duration: TimeInterval
    public var sampledAt: TimeInterval

    public init(
        track: TrackMetadata?,
        state: PlaybackState,
        position: TimeInterval,
        duration: TimeInterval,
        sampledAt: TimeInterval
    ) {
        self.track = track
        self.state = state
        self.duration = duration.isFinite ? max(0, duration) : 0
        let safePosition = position.isFinite ? max(0, position) : 0
        self.position = self.duration > 0 ? min(safePosition, self.duration) : safePosition
        self.sampledAt = sampledAt.isFinite ? sampledAt : 0
    }

    public static let stopped = PlaybackSnapshot(
        track: nil,
        state: .stopped,
        position: 0,
        duration: 0,
        sampledAt: 0
    )

    public var isPlaying: Bool { state == .playing }
}

public struct AudioEnergySnapshot: Codable, Hashable, Sendable {
    public static let spectrumBandCount = 32

    public var bass: Float
    public var mid: Float
    public var treble: Float
    public var rms: Float
    public var onsetPulse: Float
    public var isFallbackAmbient: Bool
    public var sampledAt: TimeInterval
    public var spectrumBands: [Float]

    public init(
        bass: Float,
        mid: Float,
        treble: Float,
        rms: Float,
        onsetPulse: Float,
        isFallbackAmbient: Bool,
        sampledAt: TimeInterval,
        spectrumBands: [Float] = Array(repeating: 0, count: AudioEnergySnapshot.spectrumBandCount)
    ) {
        self.bass = Self.normalize(bass)
        self.mid = Self.normalize(mid)
        self.treble = Self.normalize(treble)
        self.rms = Self.normalize(rms)
        self.onsetPulse = Self.normalize(onsetPulse)
        self.isFallbackAmbient = isFallbackAmbient
        self.sampledAt = sampledAt.isFinite ? sampledAt : 0
        self.spectrumBands = Self.normalizeBands(spectrumBands)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let bass = try container.decode(Float.self, forKey: .bass)
        let mid = try container.decode(Float.self, forKey: .mid)
        let treble = try container.decode(Float.self, forKey: .treble)
        let rms = try container.decode(Float.self, forKey: .rms)
        let onsetPulse = try container.decode(Float.self, forKey: .onsetPulse)
        let isFallbackAmbient = try container.decode(Bool.self, forKey: .isFallbackAmbient)
        let sampledAt = try container.decode(TimeInterval.self, forKey: .sampledAt)
        let spectrumBands = try container.decodeIfPresent([Float].self, forKey: .spectrumBands)
            ?? Array(repeating: 0, count: Self.spectrumBandCount)
        self.init(
            bass: bass,
            mid: mid,
            treble: treble,
            rms: rms,
            onsetPulse: onsetPulse,
            isFallbackAmbient: isFallbackAmbient,
            sampledAt: sampledAt,
            spectrumBands: spectrumBands
        )
    }

    public static let zero = AudioEnergySnapshot(
        bass: 0,
        mid: 0,
        treble: 0,
        rms: 0,
        onsetPulse: 0,
        isFallbackAmbient: false,
        sampledAt: 0,
        spectrumBands: Array(repeating: 0, count: AudioEnergySnapshot.spectrumBandCount)
    )

    private static func normalize(_ value: Float) -> Float {
        value.isFinite ? min(1, max(0, value)) : 0
    }

    private static func normalizeBands(_ bands: [Float]) -> [Float] {
        var normalized = Array(repeating: Float(0), count: spectrumBandCount)
        let count = min(spectrumBandCount, bands.count)
        for index in 0..<count {
            normalized[index] = normalize(bands[index])
        }
        return normalized
    }
}
