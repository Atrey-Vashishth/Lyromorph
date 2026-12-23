import Foundation

public enum VisualizerThemeKind: String, Codable, CaseIterable, Hashable, Sendable {
    case constellation
    case kineticTypography
    case messagesMap
    case minimalCanvas

    case styleShip
    case styleVisual
    case styleScatter
    case styleReel
    case styleMosaic
    case styleSlant
    case styleStrip
    case styleBranches
    case styleHalo

    case styleElastic
    case styleStomp
    case styleWarp
    case styleRecoil
    case styleFlex

    case styleFisheye
    case styleFisheyeVisual
    case styleGlide
    case styleIris
    case styleFollowFocus
    case styleConstellation
    case styleReticle

    case styleEcho
    case stylePrism
    case styleHinge
    case styleTorque
    case styleRush
    case styleCodestyle
    case styleCodestyleVisual

    case styleBroadside
    case styleTypeset
    case styleClippings
    case styleSilverType
    case styleHighlighter

    case stylePortal
    case styleStoryboard
    case styleScript
    case styleCutscene
    case styleNativeDesign
    case styleNativeDesignNotes
    case styleNativeDesignMail
    case styleNativeDesignNotifications
    case styleAmbientLockScreen

    public var displayName: String {
        switch self {
        case .constellation: "Constellation"
        case .kineticTypography: "Kinetic Typography"
        case .messagesMap: "Messages + Map"
        case .minimalCanvas: "Minimal / Canvas"
        case .styleShip: "Ship"
        case .styleVisual: "Visual"
        case .styleScatter: "Scatter"
        case .styleReel: "Reel"
        case .styleMosaic: "Mosaic"
        case .styleSlant: "Slant"
        case .styleStrip: "Strip"
        case .styleBranches: "Branches"
        case .styleHalo: "Halo"
        case .styleElastic: "Elastic"
        case .styleStomp: "Stomp"
        case .styleWarp: "Warp"
        case .styleRecoil: "Recoil"
        case .styleFlex: "Flex"
        case .styleFisheye: "Fisheye"
        case .styleFisheyeVisual: "Fisheye Visual"
        case .styleGlide: "Glide"
        case .styleIris: "Iris"
        case .styleFollowFocus: "Follow Focus"
        case .styleConstellation: "Constellation"
        case .styleReticle: "Reticle"
        case .styleEcho: "Echo"
        case .stylePrism: "Prism"
        case .styleHinge: "Hinge"
        case .styleTorque: "Torque"
        case .styleRush: "Rush"
        case .styleCodestyle: "Codestyle"
        case .styleCodestyleVisual: "Codestyle Visual"
        case .styleBroadside: "Broadside"
        case .styleTypeset: "Typeset"
        case .styleClippings: "Clippings"
        case .styleSilverType: "Silver Type"
        case .styleHighlighter: "Highlighter"
        case .stylePortal: "Portal"
        case .styleStoryboard: "Storyboard"
        case .styleScript: "Script"
        case .styleCutscene: "Cutscene"
        case .styleNativeDesign: "Native Design"
        case .styleNativeDesignNotes: "Notes"
        case .styleNativeDesignMail: "Mail"
        case .styleNativeDesignNotifications: "Notifications"
        case .styleAmbientLockScreen: "Ambient Lock Screen"
        }
    }
}

public enum DisplayMode: String, Codable, CaseIterable, Hashable, Sendable {
    case single
    case mirrored
    case split
}

public enum WindowLifecycleState: String, Codable, Hashable, Sendable {
    case menuBarIdle
    case dedicatedSingle
    case dedicatedSplit
    case dedicatedMirrored
    case screensaverActive
}

public struct GlobalShortcut: Codable, Hashable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32

    public init(keyCode: UInt32 = 49, modifiers: UInt32 = 2_304) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

public struct AppSettings: Codable, Hashable, Sendable {
    public var edgeGlow: EdgeGlowConfig
    public var selectedTheme: VisualizerThemeKind
    public var showsClock: Bool
    public var displayMode: DisplayMode
    public var screensaverTimeout: TimeInterval
    public var allowScreensaverWhenPaused: Bool
    public var backdropMode: MinimalBackdropMode
    public var globalShortcut: GlobalShortcut?
    public var appleTTMLProviderEnabled: Bool
    public var llmEnrichmentEnabled: Bool
    public var showDockIcon: Bool
    public var ambientMotionPaused: Bool
    public var typography: TypographySettings
    public var autoSyncColors: Bool
    public var lyricTextOverride: RGBColor?
    public var highlightOverride: RGBColor?
    public var secondaryTextOverride: RGBColor?
    public var backgroundMode: BackgroundMode
    public var keepAwakeDuringPlayback: Bool
    public var screensaverPlayerEnabled: Bool
    public var nonLockscreenVisibility: Bool
    public var contextualLocationCardsEnabled: Bool
    public var displayConfiguration: DisplayConfiguration?
    public var showRomanization: Bool
    public var showMenuBarLyricTicker: Bool
    public var showDiagnosticsHUD: Bool
    public var batterySaverFramePacing: Bool
    public var audioGain: AudioGainSettings
    public var customSceneProfiles: [SceneProfile]
    public var floatingLyrics: FloatingLyricsConfig
    public var miniPlayer: MiniPlayerConfig
    public var showLyricTranslation: Bool
    public var translationTargetLanguage: String
    public var autoThemeByEnergy: Bool
    public var pinnedThemesByTrackID: [String: VisualizerThemeKind]
    public var playbackSource: PlaybackSourcePreference
    public var launchAtLogin: Bool
    public var autoHideWhenPausedSeconds: TimeInterval
    public var desktopWallpaper: DesktopWallpaperConfig
    public var notificationToast: NotificationToastConfig
    public var themeRotation: ThemeRotationConfig
    public var tempoLockedBreathing: Bool

    public init(
        edgeGlow: EdgeGlowConfig = EdgeGlowConfig(),
        selectedTheme: VisualizerThemeKind = .constellation,
        showsClock: Bool = true,
        displayMode: DisplayMode = .single,
        screensaverTimeout: TimeInterval = 180,
        allowScreensaverWhenPaused: Bool = false,
        backdropMode: MinimalBackdropMode = .ambientCanvas,
        globalShortcut: GlobalShortcut? = GlobalShortcut(),
        appleTTMLProviderEnabled: Bool = false,
        llmEnrichmentEnabled: Bool = false,
        showDockIcon: Bool = false,
        ambientMotionPaused: Bool = false,
        typography: TypographySettings = TypographySettings(),
        autoSyncColors: Bool = true,
        lyricTextOverride: RGBColor? = nil,
        highlightOverride: RGBColor? = nil,
        secondaryTextOverride: RGBColor? = nil,
        backgroundMode: BackgroundMode = .ambientMesh,
        keepAwakeDuringPlayback: Bool = false,
        screensaverPlayerEnabled: Bool = true,
        nonLockscreenVisibility: Bool = true,
        contextualLocationCardsEnabled: Bool = false,
        displayConfiguration: DisplayConfiguration? = nil,
        showRomanization: Bool = false,
        showMenuBarLyricTicker: Bool = false,
        showDiagnosticsHUD: Bool = false,
        batterySaverFramePacing: Bool = true,
        audioGain: AudioGainSettings = AudioGainSettings(),
        customSceneProfiles: [SceneProfile] = [],
        floatingLyrics: FloatingLyricsConfig = FloatingLyricsConfig(),
        miniPlayer: MiniPlayerConfig = MiniPlayerConfig(),
        showLyricTranslation: Bool = false,
        translationTargetLanguage: String = "en",
        autoThemeByEnergy: Bool = false,
        pinnedThemesByTrackID: [String: VisualizerThemeKind] = [:],
        playbackSource: PlaybackSourcePreference = .auto,
        launchAtLogin: Bool = false,
        autoHideWhenPausedSeconds: TimeInterval = 0,
        desktopWallpaper: DesktopWallpaperConfig = DesktopWallpaperConfig(),
        notificationToast: NotificationToastConfig = NotificationToastConfig(),
        themeRotation: ThemeRotationConfig = ThemeRotationConfig(),
        tempoLockedBreathing: Bool = true
    ) {
        self.edgeGlow = edgeGlow
        self.selectedTheme = selectedTheme
        self.showsClock = showsClock
        self.displayMode = displayMode
        self.screensaverTimeout = screensaverTimeout.isFinite ? max(5, screensaverTimeout) : 180
        self.allowScreensaverWhenPaused = allowScreensaverWhenPaused
        self.backdropMode = backdropMode
        self.globalShortcut = globalShortcut
        self.appleTTMLProviderEnabled = appleTTMLProviderEnabled
        self.llmEnrichmentEnabled = llmEnrichmentEnabled
        self.showDockIcon = showDockIcon
        self.ambientMotionPaused = ambientMotionPaused
        self.typography = typography
        self.autoSyncColors = autoSyncColors
        self.lyricTextOverride = lyricTextOverride
        self.highlightOverride = highlightOverride
        self.secondaryTextOverride = secondaryTextOverride
        self.backgroundMode = backgroundMode
        self.keepAwakeDuringPlayback = keepAwakeDuringPlayback
        self.screensaverPlayerEnabled = screensaverPlayerEnabled
        self.nonLockscreenVisibility = nonLockscreenVisibility
        self.contextualLocationCardsEnabled = contextualLocationCardsEnabled
        self.displayConfiguration = displayConfiguration
        self.showRomanization = showRomanization
        self.showMenuBarLyricTicker = showMenuBarLyricTicker
        self.showDiagnosticsHUD = showDiagnosticsHUD
        self.batterySaverFramePacing = batterySaverFramePacing
        self.audioGain = audioGain
        self.customSceneProfiles = customSceneProfiles
        self.floatingLyrics = floatingLyrics
        self.miniPlayer = miniPlayer
        self.showLyricTranslation = showLyricTranslation
        let trimmedLang = translationTargetLanguage.trimmingCharacters(in: .whitespacesAndNewlines)
        self.translationTargetLanguage = trimmedLang.isEmpty ? "en" : trimmedLang
        self.autoThemeByEnergy = autoThemeByEnergy
        self.pinnedThemesByTrackID = pinnedThemesByTrackID
        self.playbackSource = playbackSource
        self.launchAtLogin = launchAtLogin
        self.autoHideWhenPausedSeconds = autoHideWhenPausedSeconds.isFinite
            ? min(600, max(0, autoHideWhenPausedSeconds))
            : 0
        self.desktopWallpaper = desktopWallpaper
        self.notificationToast = notificationToast
        self.themeRotation = themeRotation
        self.tempoLockedBreathing = tempoLockedBreathing
    }

    private enum CodingKeys: String, CodingKey {
        case edgeGlow, selectedTheme, showsClock, displayMode, screensaverTimeout
        case allowScreensaverWhenPaused, backdropMode, globalShortcut
        case appleTTMLProviderEnabled, llmEnrichmentEnabled, showDockIcon, ambientMotionPaused
        case typography, autoSyncColors, lyricTextOverride, highlightOverride, secondaryTextOverride
        case backgroundMode, keepAwakeDuringPlayback, screensaverPlayerEnabled
        case nonLockscreenVisibility, contextualLocationCardsEnabled, displayConfiguration
        case showRomanization, showMenuBarLyricTicker, showDiagnosticsHUD
        case batterySaverFramePacing, audioGain, customSceneProfiles
        case floatingLyrics, miniPlayer, showLyricTranslation, translationTargetLanguage
        case autoThemeByEnergy, pinnedThemesByTrackID, playbackSource, launchAtLogin
        case autoHideWhenPausedSeconds
        case desktopWallpaper, notificationToast, themeRotation, tempoLockedBreathing
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let backdropRaw = try container.decodeIfPresent(String.self, forKey: .backdropMode)
        let backdropMode = backdropRaw.flatMap(MinimalBackdropMode.init(rawValue:)) ?? .ambientCanvas
        let backgroundRaw = try container.decodeIfPresent(String.self, forKey: .backgroundMode)
        let backgroundMode = backgroundRaw.flatMap(BackgroundMode.init(rawValue:))
            ?? (backdropMode == .pureBlack ? .pureBlack : .ambientMesh)
        let themeRaw = try container.decodeIfPresent(String.self, forKey: .selectedTheme)
        let selectedTheme = themeRaw.flatMap(VisualizerThemeKind.init(rawValue:)) ?? .constellation
        let displayModeRaw = try container.decodeIfPresent(String.self, forKey: .displayMode)
        let displayMode = displayModeRaw.flatMap(DisplayMode.init(rawValue:)) ?? .single
        try self.init(
            edgeGlow: container.decode(EdgeGlowConfig.self, forKey: .edgeGlow),
            selectedTheme: selectedTheme,
            showsClock: container.decode(Bool.self, forKey: .showsClock),
            displayMode: displayMode,
            screensaverTimeout: container.decode(TimeInterval.self, forKey: .screensaverTimeout),
            allowScreensaverWhenPaused: container.decode(Bool.self, forKey: .allowScreensaverWhenPaused),
            backdropMode: backdropMode,
            globalShortcut: container.decodeIfPresent(GlobalShortcut.self, forKey: .globalShortcut),
            appleTTMLProviderEnabled: container.decode(Bool.self, forKey: .appleTTMLProviderEnabled),
            llmEnrichmentEnabled: container.decode(Bool.self, forKey: .llmEnrichmentEnabled),
            showDockIcon: container.decodeIfPresent(Bool.self, forKey: .showDockIcon) ?? false,
            ambientMotionPaused: container.decodeIfPresent(Bool.self, forKey: .ambientMotionPaused) ?? false,
            typography: container.decodeIfPresent(TypographySettings.self, forKey: .typography) ?? TypographySettings(),
            autoSyncColors: container.decodeIfPresent(Bool.self, forKey: .autoSyncColors) ?? true,
            lyricTextOverride: container.decodeIfPresent(RGBColor.self, forKey: .lyricTextOverride),
            highlightOverride: container.decodeIfPresent(RGBColor.self, forKey: .highlightOverride),
            secondaryTextOverride: container.decodeIfPresent(RGBColor.self, forKey: .secondaryTextOverride),
            backgroundMode: backgroundMode,
            keepAwakeDuringPlayback: container.decodeIfPresent(Bool.self, forKey: .keepAwakeDuringPlayback) ?? false,
            screensaverPlayerEnabled: container.decodeIfPresent(Bool.self, forKey: .screensaverPlayerEnabled) ?? true,
            nonLockscreenVisibility: container.decodeIfPresent(Bool.self, forKey: .nonLockscreenVisibility) ?? true,
            contextualLocationCardsEnabled: container.decodeIfPresent(Bool.self, forKey: .contextualLocationCardsEnabled) ?? false,
            displayConfiguration: container.decodeIfPresent(DisplayConfiguration.self, forKey: .displayConfiguration),
            showRomanization: container.decodeIfPresent(Bool.self, forKey: .showRomanization) ?? false,
            showMenuBarLyricTicker: container.decodeIfPresent(Bool.self, forKey: .showMenuBarLyricTicker) ?? false,
            showDiagnosticsHUD: container.decodeIfPresent(Bool.self, forKey: .showDiagnosticsHUD) ?? false,
            batterySaverFramePacing: container.decodeIfPresent(Bool.self, forKey: .batterySaverFramePacing) ?? true,
            audioGain: container.decodeIfPresent(AudioGainSettings.self, forKey: .audioGain) ?? AudioGainSettings(),
            customSceneProfiles: container.decodeIfPresent([SceneProfile].self, forKey: .customSceneProfiles) ?? [],
            floatingLyrics: container.decodeIfPresent(FloatingLyricsConfig.self, forKey: .floatingLyrics) ?? FloatingLyricsConfig(),
            miniPlayer: container.decodeIfPresent(MiniPlayerConfig.self, forKey: .miniPlayer) ?? MiniPlayerConfig(),
            showLyricTranslation: container.decodeIfPresent(Bool.self, forKey: .showLyricTranslation) ?? false,
            translationTargetLanguage: container.decodeIfPresent(String.self, forKey: .translationTargetLanguage) ?? "en",
            autoThemeByEnergy: container.decodeIfPresent(Bool.self, forKey: .autoThemeByEnergy) ?? false,
            pinnedThemesByTrackID: Self.decodePinnedThemes(from: container),
            playbackSource: (container.decodeIfPresent(String.self, forKey: .playbackSource))
                .flatMap(PlaybackSourcePreference.init(rawValue:)) ?? .auto,
            launchAtLogin: container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false,
            autoHideWhenPausedSeconds: container.decodeIfPresent(TimeInterval.self, forKey: .autoHideWhenPausedSeconds) ?? 0,
            desktopWallpaper: container.decodeIfPresent(DesktopWallpaperConfig.self, forKey: .desktopWallpaper) ?? DesktopWallpaperConfig(),
            notificationToast: container.decodeIfPresent(NotificationToastConfig.self, forKey: .notificationToast) ?? NotificationToastConfig(),
            themeRotation: container.decodeIfPresent(ThemeRotationConfig.self, forKey: .themeRotation) ?? ThemeRotationConfig(),
            tempoLockedBreathing: container.decodeIfPresent(Bool.self, forKey: .tempoLockedBreathing) ?? true
        )
    }

    private static func decodePinnedThemes(
        from container: KeyedDecodingContainer<CodingKeys>
    ) -> [String: VisualizerThemeKind] {
        guard let rawMap = try? container.decodeIfPresent([String: String].self, forKey: .pinnedThemesByTrackID) else {
            return [:]
        }
        var result: [String: VisualizerThemeKind] = [:]
        for (trackID, rawTheme) in rawMap {
            if let theme = VisualizerThemeKind(rawValue: rawTheme) {
                result[trackID] = theme
            }
        }
        return result
    }
}
