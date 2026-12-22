import Foundation

public struct AudioGainSettings: Codable, Hashable, Sendable {
    public static let sensitivityRange: ClosedRange<Double> = 0.5...2.5
    public static let noiseGateRange: ClosedRange<Double> = 0.0...0.25

    public var sensitivity: Double
    public var noiseGate: Double

    public init(sensitivity: Double = 1.0, noiseGate: Double = 0.0) {
        self.sensitivity = Self.clamp(sensitivity, to: Self.sensitivityRange, fallback: 1.0)
        self.noiseGate = Self.clamp(noiseGate, to: Self.noiseGateRange, fallback: 0.0)
    }

    private enum CodingKeys: String, CodingKey {
        case sensitivity
        case noiseGate
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            sensitivity: try container.decodeIfPresent(Double.self, forKey: .sensitivity) ?? 1.0,
            noiseGate: try container.decodeIfPresent(Double.self, forKey: .noiseGate) ?? 0.0
        )
    }

    public func apply(to snapshot: AudioEnergySnapshot) -> AudioEnergySnapshot {
        guard !snapshot.isFallbackAmbient else { return snapshot }
        let gain = Float(sensitivity)
        let gate = Float(noiseGate)
        return AudioEnergySnapshot(
            bass: Self.shape(snapshot.bass, gain: gain, gate: gate),
            mid: Self.shape(snapshot.mid, gain: gain, gate: gate),
            treble: Self.shape(snapshot.treble, gain: gain, gate: gate),
            rms: Self.shape(snapshot.rms, gain: gain, gate: gate),
            onsetPulse: Self.shape(snapshot.onsetPulse, gain: gain, gate: gate),
            isFallbackAmbient: false,
            sampledAt: snapshot.sampledAt,
            spectrumBands: snapshot.spectrumBands.map { Self.shape($0, gain: gain, gate: gate) }
        )
    }

    private static func shape(_ value: Float, gain: Float, gate: Float) -> Float {
        guard value.isFinite, value >= gate else { return 0 }
        return min(1, max(0, value * gain))
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>, fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(range.upperBound, max(range.lowerBound, value))
    }
}

public enum PowerPacingPolicy {
    public static func targetFPS(
        allowsMotion: Bool,
        isLowPowerMode: Bool,
        isOnBattery: Bool,
        batterySaverEnabled: Bool
    ) -> Int {
        guard allowsMotion else { return 0 }
        if isLowPowerMode || (batterySaverEnabled && isOnBattery) {
            return 30
        }
        return 60
    }

    public static func frameLoopIntervalMilliseconds(targetFPS: Int) -> Int {
        targetFPS <= 30 ? 33 : 8
    }
}

public struct DiagnosticsSnapshot: Codable, Hashable, Sendable {
    public var deliveredFPS: Double
    public var targetFPS: Int
    public var audioSource: String
    public var powerMode: String
    public var lyricOffsetSeconds: TimeInterval
    public var lyricsProvider: String
    public var detectedBPM: Double?

    public init(
        deliveredFPS: Double,
        targetFPS: Int,
        audioSource: String,
        powerMode: String,
        lyricOffsetSeconds: TimeInterval = 0,
        lyricsProvider: String = "none",
        detectedBPM: Double? = nil
    ) {
        self.deliveredFPS = deliveredFPS.isFinite ? max(0, deliveredFPS) : 0
        self.targetFPS = max(0, targetFPS)
        self.audioSource = audioSource
        self.powerMode = powerMode
        self.lyricOffsetSeconds = CachedTrackData.clampTimingOffset(lyricOffsetSeconds)
        self.lyricsProvider = lyricsProvider
        self.detectedBPM = detectedBPM.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }
}

public enum MenuBarTickerFormatter {
    public static func format(line: String?, maxCharacters: Int = 36) -> String? {
        guard let line, maxCharacters > 1 else { return nil }
        let collapsed = line
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !collapsed.isEmpty else { return nil }
        guard collapsed.count > maxCharacters else { return collapsed }

        let limit = maxCharacters - 1
        let prefix = String(collapsed.prefix(limit))
        if let spaceIndex = prefix.lastIndex(of: " "),
           prefix.distance(from: prefix.startIndex, to: spaceIndex) >= max(4, limit / 2) {
            let trimmed = String(prefix[..<spaceIndex]).trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty {
                return trimmed + "…"
            }
        }
        return prefix.trimmingCharacters(in: .whitespaces) + "…"
    }
}
