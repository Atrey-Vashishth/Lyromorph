public enum LyricPresentationFamily: String, Codable, CaseIterable, Hashable, Sendable {
    case wordLayouts, stretchAndImpact, cameraAndLens, layersAndDepth, paperAndPrint, interfacesAndScenes

    public var displayName: String {
        switch self {
        case .wordLayouts: "Word Layouts"
        case .stretchAndImpact: "Stretch & Impact"
        case .cameraAndLens: "Camera & Lens"
        case .layersAndDepth: "Layers & Depth"
        case .paperAndPrint: "Paper & Print"
        case .interfacesAndScenes: "Interfaces & Scenes"
        }
    }
}

extension VisualizerThemeKind {
    public var family: LyricPresentationFamily? {
        switch self {
        case .constellation, .kineticTypography, .messagesMap, .minimalCanvas:
            nil
        case .styleShip, .styleVisual, .styleScatter, .styleReel, .styleMosaic, .styleSlant,
             .styleStrip, .styleBranches, .styleHalo:
            .wordLayouts
        case .styleElastic, .styleStomp, .styleWarp, .styleRecoil, .styleFlex:
            .stretchAndImpact
        case .styleFisheye, .styleFisheyeVisual, .styleGlide, .styleIris, .styleFollowFocus, .styleConstellation,
             .styleReticle:
            .cameraAndLens
        case .styleEcho, .stylePrism, .styleHinge, .styleTorque, .styleRush,
             .styleCodestyle, .styleCodestyleVisual:
            .layersAndDepth
        case .styleBroadside, .styleTypeset, .styleClippings, .styleSilverType, .styleHighlighter:
            .paperAndPrint
        case .stylePortal, .styleStoryboard, .styleScript, .styleCutscene,
             .styleNativeDesign, .styleNativeDesignNotes, .styleNativeDesignMail,
             .styleNativeDesignNotifications, .styleAmbientLockScreen:
            .interfacesAndScenes
        }
    }

    public var isClassicTheme: Bool {
        family == nil
    }
}

public struct PresentationThemeSection: Equatable, Sendable {
    public let id: String
    public let title: String
    public let themes: [VisualizerThemeKind]
}

public enum PresentationCatalog {
    public static let classicThemes: [VisualizerThemeKind] = [
        .constellation, .kineticTypography, .messagesMap, .minimalCanvas
    ]

    public static let newThemes: [VisualizerThemeKind] = VisualizerThemeKind.allCases.filter {
        !$0.isClassicTheme
    }

    public static let allSections: [PresentationThemeSection] = [
        PresentationThemeSection(id: "classic", title: "Classic", themes: classicThemes)
    ] + LyricPresentationFamily.allCases.map { family in
        PresentationThemeSection(
            id: family.rawValue,
            title: family.displayName,
            themes: newThemes.filter { $0.family == family }
        )
    }

    public static var availableSections: [PresentationThemeSection] {
        allSections
    }
}
