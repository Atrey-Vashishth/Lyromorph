import Foundation

public struct DesktopWallpaperConfig: Codable, Hashable, Sendable {
    public var isEnabled: Bool
    public var dimWhenPaused: Bool
    public var opacity: Double

    public init(
        isEnabled: Bool = false,
        dimWhenPaused: Bool = true,
        opacity: Double = 0.88
    ) {
        self.isEnabled = isEnabled
        self.dimWhenPaused = dimWhenPaused
        self.opacity = opacity.isFinite ? min(1.0, max(0.25, opacity)) : 0.88
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, dimWhenPaused, opacity
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            isEnabled: try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false,
            dimWhenPaused: try container.decodeIfPresent(Bool.self, forKey: .dimWhenPaused) ?? true,
            opacity: try container.decodeIfPresent(Double.self, forKey: .opacity) ?? 0.88
        )
    }
}

public struct NotificationToastConfig: Codable, Hashable, Sendable {
    public var isEnabled: Bool
    public var durationSeconds: Double
    public var showMenuBarWaveform: Bool

    public init(
        isEnabled: Bool = false,
        durationSeconds: Double = 3.0,
        showMenuBarWaveform: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.durationSeconds = durationSeconds.isFinite ? min(8.0, max(1.5, durationSeconds)) : 3.0
        self.showMenuBarWaveform = showMenuBarWaveform
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, durationSeconds, showMenuBarWaveform
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            isEnabled: try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false,
            durationSeconds: try container.decodeIfPresent(Double.self, forKey: .durationSeconds) ?? 3.0,
            showMenuBarWaveform: try container.decodeIfPresent(Bool.self, forKey: .showMenuBarWaveform) ?? false
        )
    }
}

public enum ThemeRotationTrigger: String, Codable, CaseIterable, Hashable, Sendable {
    case onTrackChange
    case everyTwoMinutes
    case everyFiveMinutes

    public var displayName: String {
        switch self {
        case .onTrackChange: "Every track change"
        case .everyTwoMinutes: "Every 2 minutes"
        case .everyFiveMinutes: "Every 5 minutes"
        }
    }

    public var intervalSeconds: TimeInterval? {
        switch self {
        case .onTrackChange: nil
        case .everyTwoMinutes: 120
        case .everyFiveMinutes: 300
        }
    }
}

public struct ThemeRotationConfig: Codable, Hashable, Sendable {
    public static let defaultThemes: [VisualizerThemeKind] = [
        .constellation,
        .styleVisual,
        .styleHalo,
        .kineticTypography,
        .stylePrism
    ]

    public var isEnabled: Bool
    public var themes: [VisualizerThemeKind]
    public var trigger: ThemeRotationTrigger

    public init(
        isEnabled: Bool = false,
        themes: [VisualizerThemeKind] = ThemeRotationConfig.defaultThemes,
        trigger: ThemeRotationTrigger = .onTrackChange
    ) {
        self.isEnabled = isEnabled
        self.themes = themes
        self.trigger = trigger
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, themes, trigger
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        let rawThemes = try container.decodeIfPresent([String].self, forKey: .themes)
        let parsedThemes: [VisualizerThemeKind]
        if let rawThemes {
            let valid = rawThemes.compactMap(VisualizerThemeKind.init(rawValue:))
            parsedThemes = valid.isEmpty ? Self.defaultThemes : valid
        } else {
            parsedThemes = Self.defaultThemes
        }
        let triggerRaw = try container.decodeIfPresent(String.self, forKey: .trigger)
        let trigger = triggerRaw.flatMap(ThemeRotationTrigger.init(rawValue:)) ?? .onTrackChange
        self.init(isEnabled: isEnabled, themes: parsedThemes, trigger: trigger)
    }
}

public struct ThemeRotationEngine: Sendable {
    private var currentIndex: Int = 0
    private var lastRotatedAt: TimeInterval?

    public init() {}

    public mutating func reset(currentTheme: VisualizerThemeKind? = nil, config: ThemeRotationConfig, now: TimeInterval? = nil) {
        if let currentTheme, let idx = config.themes.firstIndex(of: currentTheme) {
            currentIndex = idx
        } else {
            currentIndex = 0
        }
        lastRotatedAt = now
    }

    public mutating func nextThemeOnTrackChange(config: ThemeRotationConfig, now: TimeInterval) -> VisualizerThemeKind? {
        guard config.isEnabled, config.trigger == .onTrackChange, config.themes.count >= 2 else { return nil }
        currentIndex = (currentIndex + 1) % config.themes.count
        lastRotatedAt = now
        return config.themes[currentIndex]
    }

    public mutating func nextThemeIfDue(config: ThemeRotationConfig, now: TimeInterval) -> VisualizerThemeKind? {
        guard config.isEnabled,
              let interval = config.trigger.intervalSeconds,
              config.themes.count >= 2,
              now.isFinite else {
            return nil
        }
        guard let lastRotatedAt else {
            self.lastRotatedAt = now
            return nil
        }
        guard (now - lastRotatedAt) >= interval else { return nil }
        currentIndex = (currentIndex + 1) % config.themes.count
        self.lastRotatedAt = now
        return config.themes[currentIndex]
    }
}

public struct BPMEstimator: Sendable {
    private static let onsetThreshold: Float = 0.45
    private static let refractorySeconds: TimeInterval = 0.26
    private static let minInterval: TimeInterval = 0.30
    private static let maxInterval: TimeInterval = 1.20
    private static let maxHistory = 12
    private static let staleTimeout: TimeInterval = 6.0

    public private(set) var currentBPM: Double?
    private var wasAboveThreshold = false
    private var lastOnsetTime: TimeInterval?
    private var intervals: [TimeInterval] = []

    public init() {}

    public var breathingDuration: TimeInterval {
        guard let bpm = currentBPM, bpm.isFinite, bpm > 0 else { return 4.0 }
        // Lock breathing cycle to 8 beats for a calm, musical swell (clamped 2.0...6.0s).
        let cycle = (60.0 / bpm) * 8.0
        return min(6.0, max(2.0, cycle))
    }

    public mutating func reset() {
        currentBPM = nil
        wasAboveThreshold = false
        lastOnsetTime = nil
        intervals.removeAll()
    }

    @discardableResult
    public mutating func ingest(audio: AudioEnergySnapshot, now: TimeInterval) -> Double? {
        guard now.isFinite else { return currentBPM }
        if audio.isFallbackAmbient {
            wasAboveThreshold = false
            if let last = lastOnsetTime, (now - last) > Self.staleTimeout {
                reset()
            }
            return currentBPM
        }

        let pulse = audio.onsetPulse.isFinite ? audio.onsetPulse : 0
        let above = pulse >= Self.onsetThreshold
        if above && !wasAboveThreshold {
            if let last = lastOnsetTime {
                let delta = now - last
                if delta >= Self.refractorySeconds {
                    lastOnsetTime = now
                    if delta >= Self.minInterval && delta <= Self.maxInterval {
                        intervals.append(delta)
                        if intervals.count > Self.maxHistory {
                            intervals.removeFirst()
                        }
                        if intervals.count >= 4 {
                            let sorted = intervals.sorted()
                            let mid = sorted.count / 2
                            let median = sorted.count.isMultiple(of: 2)
                                ? (sorted[mid - 1] + sorted[mid]) * 0.5
                                : sorted[mid]
                            if median > 0 {
                                var bpm = 60.0 / median
                                while bpm < 70 { bpm *= 2 }
                                while bpm > 180 { bpm *= 0.5 }
                                currentBPM = bpm.rounded()
                            }
                        }
                    }
                }
            } else {
                lastOnsetTime = now
            }
        } else if let last = lastOnsetTime, (now - last) > Self.staleTimeout {
            reset()
        }
        wasAboveThreshold = above
        return currentBPM
    }
}

public struct SavedLyricQuote: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var text: String
    public var trackID: String
    public var trackTitle: String
    public var artist: String
    public var album: String
    public var timestamp: TimeInterval
    public var savedAt: Date

    public init(
        id: String = UUID().uuidString,
        text: String,
        trackID: String,
        trackTitle: String,
        artist: String,
        album: String,
        timestamp: TimeInterval,
        savedAt: Date = Date()
    ) {
        self.id = id
        self.text = text
        self.trackID = trackID
        self.trackTitle = trackTitle
        self.artist = artist
        self.album = album
        self.timestamp = timestamp.isFinite ? max(0, timestamp) : 0
        self.savedAt = savedAt
    }
}

public struct ListeningHistoryEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var trackID: String
    public var title: String
    public var artist: String
    public var album: String
    public var playCount: Int
    public var lastPlayedAt: Date

    public init(
        id: String? = nil,
        trackID: String,
        title: String,
        artist: String,
        album: String,
        playCount: Int = 1,
        lastPlayedAt: Date = Date()
    ) {
        self.id = id ?? trackID
        self.trackID = trackID
        self.title = title
        self.artist = artist
        self.album = album
        self.playCount = max(1, playCount)
        self.lastPlayedAt = lastPlayedAt
    }
}

public struct JournalSnapshot: Codable, Hashable, Sendable {
    public var quotes: [SavedLyricQuote]
    public var history: [ListeningHistoryEntry]

    public init(
        quotes: [SavedLyricQuote] = [],
        history: [ListeningHistoryEntry] = []
    ) {
        self.quotes = quotes
        self.history = history
    }
}

public struct TapToTimeSession: Equatable, Sendable {
    public let lines: [String]
    public private(set) var timestamps: [TimeInterval]

    public var nextLineIndex: Int { timestamps.count }
    public var isComplete: Bool { timestamps.count >= lines.count }

    public init(lines: [String]) {
        self.lines = lines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        self.timestamps = []
    }

    @discardableResult
    public mutating func stampCurrentLine(at position: TimeInterval) -> Bool {
        guard !isComplete else { return false }
        let safe = position.isFinite ? max(0, position) : 0
        let monotonic = timestamps.last.map { max(safe, $0 + 0.05) } ?? safe
        timestamps.append(monotonic)
        return true
    }

    @discardableResult
    public mutating func stepBack() -> Bool {
        guard !timestamps.isEmpty else { return false }
        timestamps.removeLast()
        return true
    }

    public func buildTimedLyrics(trackDuration: TimeInterval, providerID: String = "user-imported") -> TimedTrackLyrics {
        let count = min(lines.count, timestamps.count)
        guard count > 0 else {
            return TimedTrackLyrics(lines: [], quality: .unsynced, providerID: providerID)
        }
        var timedLines: [TimedLine] = []
        for idx in 0..<count {
            let start = timestamps[idx]
            let fallbackEnd = max(start + 2.0, trackDuration > start ? min(trackDuration, start + 5.0) : start + 3.0)
            let end = idx + 1 < count ? max(start + 0.1, timestamps[idx + 1]) : fallbackEnd
            let word = TimedWord(text: lines[idx], start: start, end: end)
            timedLines.append(TimedLine(words: [word], start: start, end: end))
        }
        return TimedTrackLyrics(lines: timedLines, quality: .lineInterpolated, providerID: providerID)
    }

    public func exportLRC() -> String {
        let count = min(lines.count, timestamps.count)
        guard count > 0 else { return "" }
        return (0..<count).map { idx in
            let t = max(0, timestamps[idx])
            let totalHundredths = Int((t * 100.0).rounded())
            let mins = totalHundredths / 6_000
            let secs = (totalHundredths / 100) % 60
            let hundredths = totalHundredths % 100
            return String(format: "[%02d:%02d.%02d]%@", mins, secs, hundredths, lines[idx])
        }.joined(separator: "\n")
    }
}

public enum SleepTimerMode: Codable, Hashable, Sendable {
    case off
    case minutes(Int)
    case endOfTrack

    public var displayName: String {
        switch self {
        case .off: "Off"
        case let .minutes(mins): "\(mins) min"
        case .endOfTrack: "End of Track"
        }
    }
}

public enum SleepTimerPolicy {
    public static let defaultFadeWindowSeconds: TimeInterval = 15.0

    public static func fadeVolumeFactor(
        remainingSeconds: TimeInterval,
        fadeWindowSeconds: TimeInterval = defaultFadeWindowSeconds
    ) -> Double {
        guard remainingSeconds.isFinite, fadeWindowSeconds.isFinite, fadeWindowSeconds > 0 else {
            return remainingSeconds <= 0 ? 0 : 1
        }
        if remainingSeconds <= 0 { return 0 }
        if remainingSeconds >= fadeWindowSeconds { return 1 }
        return min(1, max(0, remainingSeconds / fadeWindowSeconds))
    }

    public static func formattedRemaining(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(ceil(seconds))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

public enum LyromorphDeepLink: Equatable, Sendable {
    case open
    case toggleDisplay
    case toggleFloatingLyrics
    case toggleMiniPlayer
    case toggleWallpaper
    case showLyrics
    case exportCard
    case selectTheme(VisualizerThemeKind)
    case applyScene(String)
    case sleepTimer(minutes: Int)

    public static func parse(_ url: URL) -> LyromorphDeepLink? {
        guard url.scheme?.lowercased() == "lyromorph" else { return nil }
        let host = (url.host ?? "").lowercased()
        let pathParts = url.pathComponents
            .filter { $0 != "/" && !$0.isEmpty }
            .map { $0.removingPercentEncoding ?? $0 }

        switch host {
        case "open", "player", "":
            return .open
        case "toggle-display":
            return .toggleDisplay
        case "toggle-floating":
            return .toggleFloatingLyrics
        case "toggle-mini":
            return .toggleMiniPlayer
        case "toggle-wallpaper":
            return .toggleWallpaper
        case "lyrics":
            return .showLyrics
        case "export-card":
            return .exportCard
        case "theme":
            guard let raw = pathParts.first,
                  let theme = VisualizerThemeKind.allCases.first(where: {
                      $0.rawValue.caseInsensitiveCompare(raw) == .orderedSame ||
                          $0.displayName.caseInsensitiveCompare(raw) == .orderedSame
                  }) else {
                return nil
            }
            return .selectTheme(theme)
        case "scene":
            guard let name = pathParts.first, !name.isEmpty else { return nil }
            return .applyScene(name)
        case "sleep":
            guard let raw = pathParts.first else { return nil }
            if raw.lowercased() == "off" || raw == "0" {
                return .sleepTimer(minutes: 0)
            }
            guard let mins = Int(raw), mins > 0, mins <= 240 else { return nil }
            return .sleepTimer(minutes: mins)
        default:
            return nil
        }
    }
}
