import SwiftUI
import LyromorphCore

struct LayeredTextFamilyView: View {
    let route: PresentationRoute
    let frame: PresentationFrame

    var body: some View {
        switch route {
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
        default:
            VisualEmptyState(quality: frame.quality, palette: frame.palette, hasTrack: true)
        }
    }
}
