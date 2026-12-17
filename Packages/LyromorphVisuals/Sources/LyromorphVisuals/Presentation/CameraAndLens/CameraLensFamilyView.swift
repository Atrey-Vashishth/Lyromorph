import SwiftUI
import LyromorphCore

struct CameraLensFamilyView: View {
    let route: PresentationRoute
    let frame: PresentationFrame

    var body: some View {
        switch route {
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
        default:
            VisualEmptyState(quality: frame.quality, palette: frame.palette, hasTrack: true)
        }
    }
}
