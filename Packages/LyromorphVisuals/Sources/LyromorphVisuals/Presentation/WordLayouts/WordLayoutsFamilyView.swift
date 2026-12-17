import SwiftUI
import LyromorphCore

struct WordLayoutsFamilyView: View {
    let route: PresentationRoute
    let frame: PresentationFrame

    var body: some View {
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
        default:
            VisualEmptyState(quality: frame.quality, palette: frame.palette, hasTrack: true)
        }
    }
}
