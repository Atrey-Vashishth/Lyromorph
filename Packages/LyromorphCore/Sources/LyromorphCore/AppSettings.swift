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

    case styleEcho
    case stylePrism
    case styleHinge
    case styleTorque
    case styleRush

    case styleBroadside
    case styleTypeset
    case styleClippings
    case styleSilverType
    case styleHighlighter

    case stylePortal
    case styleStoryboard
    case styleScript
    case styleCutscene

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
        case .styleEcho: "Echo"
        case .stylePrism: "Prism"
        case .styleHinge: "Hinge"
        case .styleTorque: "Torque"
        case .styleRush: "Rush"
        case .styleBroadside: "Broadside"
        case .styleTypeset: "Typeset"
        case .styleClippings: "Clippings"
        case .styleSilverType: "Silver Type"
        case .styleHighlighter: "Highlighter"
        case .stylePortal: "Portal"
        case .styleStoryboard: "Storyboard"
        case .styleScript: "Script"
        case .styleCutscene: "Cutscene"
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
        ambientMotionPaused: Bool = false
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
    }

    private enum CodingKeys: String, CodingKey {
        case edgeGlow, selectedTheme, showsClock, displayMode, screensaverTimeout
        case allowScreensaverWhenPaused, backdropMode, globalShortcut
        case appleTTMLProviderEnabled, llmEnrichmentEnabled, showDockIcon, ambientMotionPaused
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            edgeGlow: container.decode(EdgeGlowConfig.self, forKey: .edgeGlow),
            selectedTheme: container.decode(VisualizerThemeKind.self, forKey: .selectedTheme),
            showsClock: container.decode(Bool.self, forKey: .showsClock),
            displayMode: container.decode(DisplayMode.self, forKey: .displayMode),
            screensaverTimeout: container.decode(TimeInterval.self, forKey: .screensaverTimeout),
            allowScreensaverWhenPaused: container.decode(Bool.self, forKey: .allowScreensaverWhenPaused),
            backdropMode: container.decode(MinimalBackdropMode.self, forKey: .backdropMode),
            globalShortcut: container.decodeIfPresent(GlobalShortcut.self, forKey: .globalShortcut),
            appleTTMLProviderEnabled: container.decode(Bool.self, forKey: .appleTTMLProviderEnabled),
            llmEnrichmentEnabled: container.decode(Bool.self, forKey: .llmEnrichmentEnabled),
            showDockIcon: container.decodeIfPresent(Bool.self, forKey: .showDockIcon) ?? false,
            ambientMotionPaused: container.decodeIfPresent(Bool.self, forKey: .ambientMotionPaused) ?? false
        )
    }
}
