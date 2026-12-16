import SwiftUI
import LyromorphCore

struct StretchImpactFamilyView: View {
    let route: PresentationRoute
    let frame: PresentationFrame

    var body: some View {
        switch route {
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
        default:
            VisualEmptyState(quality: frame.quality, palette: frame.palette, hasTrack: true)
        }
    }
}
