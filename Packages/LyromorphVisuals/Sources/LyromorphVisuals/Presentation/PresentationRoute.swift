import LyromorphCore

enum PresentationRoute: String, Equatable, Sendable, CaseIterable {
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

    init?(style: VisualizerThemeKind) {
        guard style.family != nil else { return nil }
        self.init(rawValue: style.rawValue)
    }

    var style: VisualizerThemeKind? {
        VisualizerThemeKind(rawValue: rawValue)
    }

    var family: LyricPresentationFamily? {
        style?.family
    }
}
