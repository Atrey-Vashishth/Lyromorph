import Foundation

public enum FloatingLyricsPosition: String, Codable, CaseIterable, Hashable, Sendable {
    case bottom
    case top
    case custom

    public var displayName: String {
        switch self {
        case .bottom: "Bottom"
        case .top: "Top"
        case .custom: "Custom"
        }
    }
}

public struct FloatingLyricsConfig: Codable, Hashable, Sendable {
    public var isEnabled: Bool
    public var clickThrough: Bool
    public var position: FloatingLyricsPosition
    public var customOriginX: Double?
    public var customOriginY: Double?
    public var opacity: Double

    public init(
        isEnabled: Bool = false,
        clickThrough: Bool = true,
        position: FloatingLyricsPosition = .bottom,
        customOriginX: Double? = nil,
        customOriginY: Double? = nil,
        opacity: Double = 0.92
    ) {
        self.isEnabled = isEnabled
        self.clickThrough = clickThrough
        self.position = position
        self.customOriginX = customOriginX.flatMap { $0.isFinite ? $0 : nil }
        self.customOriginY = customOriginY.flatMap { $0.isFinite ? $0 : nil }
        self.opacity = opacity.isFinite ? min(1.0, max(0.4, opacity)) : 0.92
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, clickThrough, position, customOriginX, customOriginY, opacity
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawPos = try container.decodeIfPresent(String.self, forKey: .position)
        let position = rawPos.flatMap(FloatingLyricsPosition.init(rawValue:)) ?? .bottom
        self.init(
            isEnabled: try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false,
            clickThrough: try container.decodeIfPresent(Bool.self, forKey: .clickThrough) ?? true,
            position: position,
            customOriginX: try container.decodeIfPresent(Double.self, forKey: .customOriginX),
            customOriginY: try container.decodeIfPresent(Double.self, forKey: .customOriginY),
            opacity: try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 0.92
        )
    }
}

public struct MiniPlayerConfig: Codable, Hashable, Sendable {
    public var isEnabled: Bool
    public var pinBesideNotch: Bool
    public var floatPlayerWindowOnTop: Bool
    public var customOriginX: Double?
    public var customOriginY: Double?

    public init(
        isEnabled: Bool = false,
        pinBesideNotch: Bool = true,
        floatPlayerWindowOnTop: Bool = false,
        customOriginX: Double? = nil,
        customOriginY: Double? = nil
    ) {
        self.isEnabled = isEnabled
        self.pinBesideNotch = pinBesideNotch
        self.floatPlayerWindowOnTop = floatPlayerWindowOnTop
        self.customOriginX = customOriginX.flatMap { $0.isFinite ? $0 : nil }
        self.customOriginY = customOriginY.flatMap { $0.isFinite ? $0 : nil }
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, pinBesideNotch, floatPlayerWindowOnTop, customOriginX, customOriginY
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            isEnabled: try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false,
            pinBesideNotch: try container.decodeIfPresent(Bool.self, forKey: .pinBesideNotch) ?? true,
            floatPlayerWindowOnTop: try container.decodeIfPresent(Bool.self, forKey: .floatPlayerWindowOnTop) ?? false,
            customOriginX: try container.decodeIfPresent(Double.self, forKey: .customOriginX),
            customOriginY: try container.decodeIfPresent(Double.self, forKey: .customOriginY)
        )
    }
}

public enum PlaybackSourcePreference: String, Codable, CaseIterable, Hashable, Sendable {
    case auto
    case appleMusic
    case spotify

    public var displayName: String {
        switch self {
        case .auto: "Auto (Apple Music & Spotify)"
        case .appleMusic: "Apple Music"
        case .spotify: "Spotify"
        }
    }
}

public enum LyricCardAspectRatio: String, Codable, CaseIterable, Hashable, Sendable {
    case square
    case story

    public var displayName: String {
        switch self {
        case .square: "Square (1:1)"
        case .story: "Story (9:16)"
        }
    }

    public var pixelSize: (width: Int, height: Int) {
        switch self {
        case .square: (1_080, 1_080)
        case .story: (1_080, 1_920)
        }
    }
}

public struct LyricsCandidate: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var artist: String
    public var album: String
    public var duration: TimeInterval
    public var quality: SyncQuality
    public var providerID: String
    public var lyrics: TimedTrackLyrics

    public init(
        id: String,
        title: String,
        artist: String,
        album: String,
        duration: TimeInterval,
        quality: SyncQuality,
        providerID: String,
        lyrics: TimedTrackLyrics
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration.isFinite ? max(0, duration) : 0
        self.quality = quality
        self.providerID = providerID
        self.lyrics = lyrics
    }
}

public enum VibeBucket: String, Codable, CaseIterable, Hashable, Sendable {
    case calm
    case groove
    case hype

    public var defaultTheme: VisualizerThemeKind {
        switch self {
        case .calm: .constellation
        case .groove: .styleVisual
        case .hype: .kineticTypography
        }
    }
}

public struct VibeThemeSelector: Sendable {
    public let dwellSeconds: TimeInterval
    public private(set) var activeBucket: VibeBucket?
    private var pendingBucket: VibeBucket?
    private var pendingSince: TimeInterval?

    public init(dwellSeconds: TimeInterval = 15.0) {
        self.dwellSeconds = dwellSeconds.isFinite ? max(0, dwellSeconds) : 15.0
    }

    public mutating func reset() {
        activeBucket = nil
        pendingBucket = nil
        pendingSince = nil
    }

    public static func bucket(for audio: AudioEnergySnapshot) -> VibeBucket {
        let rms = audio.rms.isFinite ? max(0, min(1, Double(audio.rms))) : 0
        let bass = audio.bass.isFinite ? max(0, min(1, Double(audio.bass))) : 0
        let onset = audio.onsetPulse.isFinite ? max(0, min(1, Double(audio.onsetPulse))) : 0
        let score = 0.50 * rms + 0.35 * bass + 0.15 * onset
        if score < 0.28 { return .calm }
        if score < 0.58 { return .groove }
        return .hype
    }

    public mutating func recommendedTheme(
        for audio: AudioEnergySnapshot,
        now: TimeInterval,
        pinnedTheme: VisualizerThemeKind?
    ) -> VisualizerThemeKind? {
        if let pinnedTheme {
            pendingBucket = nil
            pendingSince = nil
            return pinnedTheme
        }
        guard !audio.isFallbackAmbient, now.isFinite else { return nil }
        let candidate = Self.bucket(for: audio)
        if activeBucket == nil {
            activeBucket = candidate
            pendingBucket = nil
            pendingSince = nil
            return candidate.defaultTheme
        }
        if candidate == activeBucket {
            pendingBucket = nil
            pendingSince = nil
            return nil
        }
        if pendingBucket != candidate {
            pendingBucket = candidate
            pendingSince = now
            return nil
        }
        if let pendingSince, (now - pendingSince) >= dwellSeconds {
            activeBucket = candidate
            self.pendingBucket = nil
            self.pendingSince = nil
            return candidate.defaultTheme
        }
        return nil
    }
}

public enum AutoHideOnPausePolicy {
    public static func shouldAutoHide(
        isPlaying: Bool,
        pausedSince: TimeInterval?,
        now: TimeInterval,
        timeoutSeconds: TimeInterval
    ) -> Bool {
        guard !isPlaying,
              timeoutSeconds.isFinite,
              timeoutSeconds > 0,
              let pausedSince,
              pausedSince.isFinite,
              now.isFinite else {
            return false
        }
        return (now - pausedSince) >= timeoutSeconds
    }
}
