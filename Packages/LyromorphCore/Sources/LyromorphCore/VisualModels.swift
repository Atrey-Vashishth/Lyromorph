import Foundation

public struct RGBColor: Codable, Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var opacity: Double

    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        self.red = Self.clamp(red)
        self.green = Self.clamp(green)
        self.blue = Self.clamp(blue)
        self.opacity = Self.clamp(opacity)
    }

    private static func clamp(_ value: Double) -> Double {
        value.isFinite ? min(1, max(0, value)) : 0
    }
}

public struct ColorPalette: Codable, Hashable, Sendable {
    public var primary: RGBColor
    public var secondary: RGBColor
    public var accent: RGBColor
    public var deepBackground: RGBColor
    public var highlight: RGBColor

    public init(
        primary: RGBColor,
        secondary: RGBColor,
        accent: RGBColor,
        deepBackground: RGBColor,
        highlight: RGBColor? = nil
    ) {
        self.primary = primary
        self.secondary = secondary
        self.accent = accent
        self.deepBackground = deepBackground
        self.highlight = highlight ?? accent
    }

    private enum CodingKeys: String, CodingKey {
        case primary, secondary, accent, deepBackground, highlight
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let primary = try container.decode(RGBColor.self, forKey: .primary)
        let secondary = try container.decode(RGBColor.self, forKey: .secondary)
        let accent = try container.decode(RGBColor.self, forKey: .accent)
        let deepBackground = try container.decode(RGBColor.self, forKey: .deepBackground)
        let highlight = try container.decodeIfPresent(RGBColor.self, forKey: .highlight)
        self.init(
            primary: primary,
            secondary: secondary,
            accent: accent,
            deepBackground: deepBackground,
            highlight: highlight
        )
    }

    public static let fallback = ColorPalette(
        primary: RGBColor(red: 0.24, green: 0.48, blue: 0.95),
        secondary: RGBColor(red: 0.45, green: 0.24, blue: 0.8),
        accent: RGBColor(red: 0.2, green: 0.78, blue: 0.95),
        deepBackground: RGBColor(red: 0.015, green: 0.018, blue: 0.035)
    )

    public static let neutral = ColorPalette(
        primary: RGBColor(red: 0.68, green: 0.68, blue: 0.70),
        secondary: RGBColor(red: 0.38, green: 0.38, blue: 0.40),
        accent: RGBColor(red: 0.86, green: 0.86, blue: 0.88),
        deepBackground: RGBColor(red: 0.035, green: 0.035, blue: 0.038),
        highlight: RGBColor(red: 0.94, green: 0.94, blue: 0.96)
    )

    public func applyingOverrides(
        autoSync: Bool,
        lyricText: RGBColor?,
        highlight: RGBColor?,
        secondaryText: RGBColor?
    ) -> ColorPalette {
        guard !autoSync else { return self }
        return ColorPalette(
            primary: lyricText ?? primary,
            secondary: secondaryText ?? secondary,
            accent: accent,
            deepBackground: deepBackground,
            highlight: highlight ?? self.highlight
        )
    }
}

public enum EdgeGlowAnimationStyle: String, Codable, CaseIterable, Hashable, Sendable {
    case flowingGradient
    case breathingPulse
    case spectrumWave
    case auroraDrift
}

public enum EdgeGlowColorMode: Codable, Hashable, Sendable {
    case dynamicAlbumArt
    case customGradient([RGBColor])
}

public enum MinimalBackdropMode: String, Codable, CaseIterable, Hashable, Sendable {
    case ambientCanvas
    case pureBlack
}

public enum BackgroundMode: String, Codable, CaseIterable, Hashable, Sendable {
    case pureBlack, ambientMesh, fullBleedArtwork, fluidArtworkMask

    public var displayName: String {
        switch self {
        case .pureBlack: "Pure Black"
        case .ambientMesh: "Ambient Mesh"
        case .fullBleedArtwork: "Full-Bleed Artwork"
        case .fluidArtworkMask: "Fluid Artwork Mask"
        }
    }
}

public struct EdgeGlowConfig: Codable, Hashable, Sendable {
    public var isEnabled: Bool
    public var thickness: Double
    public var intensity: Double
    public var animationStyle: EdgeGlowAnimationStyle
    public var colorMode: EdgeGlowColorMode
    public var audioReactivity: Double
    public var cornerRadius: Double
    public var speed: Double

    public init(
        isEnabled: Bool = true,
        thickness: Double = 0.35,
        intensity: Double = 0.8,
        animationStyle: EdgeGlowAnimationStyle = .flowingGradient,
        colorMode: EdgeGlowColorMode = .dynamicAlbumArt,
        audioReactivity: Double = 0.65,
        cornerRadius: Double = 28,
        speed: Double = 1.0
    ) {
        self.isEnabled = isEnabled
        self.thickness = Self.clamp(thickness, upper: 1)
        self.intensity = Self.clamp(intensity, upper: 1.5)
        self.animationStyle = animationStyle
        self.colorMode = colorMode
        self.audioReactivity = Self.clamp(audioReactivity, upper: 1)
        self.cornerRadius = cornerRadius.isFinite ? max(0, cornerRadius) : 0
        self.speed = speed.isFinite ? min(3.0, max(0.2, speed)) : 1.0
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, thickness, intensity, animationStyle, colorMode, audioReactivity, cornerRadius, speed
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let styleRaw = try container.decodeIfPresent(String.self, forKey: .animationStyle)
        let style = styleRaw.flatMap(EdgeGlowAnimationStyle.init(rawValue:)) ?? .flowingGradient
        try self.init(
            isEnabled: container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true,
            thickness: container.decodeIfPresent(Double.self, forKey: .thickness) ?? 0.35,
            intensity: container.decodeIfPresent(Double.self, forKey: .intensity) ?? 0.8,
            animationStyle: style,
            colorMode: container.decodeIfPresent(EdgeGlowColorMode.self, forKey: .colorMode) ?? .dynamicAlbumArt,
            audioReactivity: container.decodeIfPresent(Double.self, forKey: .audioReactivity) ?? 0.65,
            cornerRadius: container.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? 28,
            speed: container.decodeIfPresent(Double.self, forKey: .speed) ?? 1.0
        )
    }

    private static func clamp(_ value: Double, upper: Double) -> Double {
        value.isFinite ? min(upper, max(0, value)) : 0
    }
}

public struct ViewportSize: Codable, Hashable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width.isFinite ? max(0, width) : 0
        self.height = height.isFinite ? max(0, height) : 0
    }
}

public struct VisualizerFrameState: Sendable {
    public var playback: PlaybackSnapshot
    public var audio: AudioEnergySnapshot
    public var lyrics: TimedTrackLyrics?
    public var enrichment: TrackEnrichment?
    public var palette: ColorPalette
    public var artworkPalette: ColorPalette?
    public var edgeGlow: EdgeGlowConfig
    public var viewport: ViewportSize
    public var showsClock: Bool
    public var allowsAmbientMotion: Bool
    public var typography: TypographySettings
    public var backgroundMode: BackgroundMode
    public var safeArea: DisplaySafeArea
    public var showRomanization: Bool
    public var showTranslation: Bool
    public var translatedLines: [Int: String]
    public var showDiagnosticsHUD: Bool
    public var diagnostics: DiagnosticsSnapshot?
    public var targetFPS: Int
    public var detectedBPM: Double?

    public var resolvedArtworkPalette: ColorPalette {
        artworkPalette ?? palette
    }

    public init(
        playback: PlaybackSnapshot,
        audio: AudioEnergySnapshot,
        lyrics: TimedTrackLyrics? = nil,
        enrichment: TrackEnrichment? = nil,
        palette: ColorPalette = .fallback,
        artworkPalette: ColorPalette? = nil,
        edgeGlow: EdgeGlowConfig = EdgeGlowConfig(),
        viewport: ViewportSize,
        showsClock: Bool = true,
        allowsAmbientMotion: Bool = true,
        typography: TypographySettings = TypographySettings(),
        backgroundMode: BackgroundMode = .ambientMesh,
        safeArea: DisplaySafeArea = .zero,
        showRomanization: Bool = false,
        showTranslation: Bool = false,
        translatedLines: [Int: String] = [:],
        showDiagnosticsHUD: Bool = false,
        diagnostics: DiagnosticsSnapshot? = nil,
        targetFPS: Int = 60,
        detectedBPM: Double? = nil
    ) {
        self.playback = playback
        self.audio = audio
        self.lyrics = lyrics
        self.enrichment = enrichment
        self.palette = palette
        self.artworkPalette = artworkPalette
        self.edgeGlow = edgeGlow
        self.viewport = viewport
        self.showsClock = showsClock
        self.allowsAmbientMotion = allowsAmbientMotion
        self.typography = typography
        self.backgroundMode = backgroundMode
        self.safeArea = safeArea
        self.showRomanization = showRomanization
        self.showTranslation = showTranslation
        self.translatedLines = translatedLines
        self.showDiagnosticsHUD = showDiagnosticsHUD
        self.diagnostics = diagnostics
        self.targetFPS = min(120, max(0, targetFPS))
        self.detectedBPM = detectedBPM.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }
}
