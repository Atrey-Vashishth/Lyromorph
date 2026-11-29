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

    public init(
        persistentID: String,
        title: String,
        artist: String,
        album: String,
        duration: TimeInterval,
        artworkData: Data? = nil
    ) {
        self.persistentID = persistentID
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration.isFinite ? max(0, duration) : 0
        self.artworkData = artworkData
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
    public var bass: Float
    public var mid: Float
    public var treble: Float
    public var rms: Float
    public var onsetPulse: Float
    public var isFallbackAmbient: Bool
    public var sampledAt: TimeInterval

    public init(
        bass: Float,
        mid: Float,
        treble: Float,
        rms: Float,
        onsetPulse: Float,
        isFallbackAmbient: Bool,
        sampledAt: TimeInterval
    ) {
        self.bass = Self.normalize(bass)
        self.mid = Self.normalize(mid)
        self.treble = Self.normalize(treble)
        self.rms = Self.normalize(rms)
        self.onsetPulse = Self.normalize(onsetPulse)
        self.isFallbackAmbient = isFallbackAmbient
        self.sampledAt = sampledAt.isFinite ? sampledAt : 0
    }

    public static let zero = AudioEnergySnapshot(
        bass: 0,
        mid: 0,
        treble: 0,
        rms: 0,
        onsetPulse: 0,
        isFallbackAmbient: false,
        sampledAt: 0
    )

    private static func normalize(_ value: Float) -> Float {
        value.isFinite ? min(1, max(0, value)) : 0
    }
}
