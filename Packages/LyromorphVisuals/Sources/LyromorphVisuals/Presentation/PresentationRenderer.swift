import SwiftUI

@MainActor
enum PresentationRenderer {
    @ViewBuilder
    static func view(for route: PresentationRoute, frame: PresentationFrame) -> some View {
        switch route {
        case .styleShip:
            ShipView(frame: frame)
        case .styleVisual:
            VisualView(frame: frame)
        case .styleScatter:
            ScatterView(frame: frame)
        case .styleReel:
            ReelView(frame: frame)
        case .styleMosaic:
            MosaicView(frame: frame)
        case .styleSlant:
            SlantView(frame: frame)
        case .styleStrip:
            StripView(frame: frame)
        case .styleBranches:
            BranchesView(frame: frame)
        case .styleHalo:
            HaloView(frame: frame)
        case .styleElastic:
            ElasticView(frame: frame)
        case .styleStomp:
            StompView(frame: frame)
        case .styleWarp:
            WarpView(frame: frame)
        case .styleRecoil:
            RecoilView(frame: frame)
        case .styleFlex:
            FlexView(frame: frame)
        case .styleFisheye:
            FisheyeView(frame: frame)
        case .styleFisheyeVisual:
            FisheyeVisualView(frame: frame)
        case .styleGlide:
            GlideView(frame: frame)
        case .styleIris:
            IrisView(frame: frame)
        case .styleFollowFocus:
            FollowFocusView(frame: frame)
        case .styleConstellation:
            ConstellationView(frame: frame)
        case .styleReticle:
            ReticleView(frame: frame)
        case .styleEcho:
            EchoView(frame: frame)
        case .stylePrism:
            PrismView(frame: frame)
        case .styleHinge:
            HingeView(frame: frame)
        case .styleTorque:
            TorqueView(frame: frame)
        case .styleRush:
            RushView(frame: frame)
        case .styleCodestyle:
            CodestyleView(frame: frame)
        case .styleCodestyleVisual:
            CodestyleVisualView(frame: frame)
        case .styleBroadside:
            BroadsideView(frame: frame)
        case .styleTypeset:
            TypesetView(frame: frame)
        case .styleClippings:
            ClippingsView(frame: frame)
        case .styleSilverType:
            SilverTypeView(frame: frame)
        case .styleHighlighter:
            HighlighterView(frame: frame)
        case .stylePortal:
            PortalView(frame: frame)
        case .styleStoryboard:
            StoryboardView(frame: frame)
        case .styleScript:
            ScriptView(frame: frame)
        case .styleCutscene:
            CutsceneView(frame: frame)
        case .styleNativeDesign:
            NativeDesignView(frame: frame)
        case .styleNativeDesignNotes:
            NotesStyleView(frame: frame)
        case .styleNativeDesignMail:
            MailStyleView(frame: frame)
        case .styleNativeDesignNotifications:
            NotificationsStyleView(frame: frame)
        case .styleAmbientLockScreen:
            AmbientLockScreenView(frame: frame)
        }
    }
}
