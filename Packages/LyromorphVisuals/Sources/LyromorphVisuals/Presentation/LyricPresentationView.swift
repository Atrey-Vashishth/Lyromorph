import SwiftUI
import LyromorphCore

public struct LyricPresentationView: View {
    public let style: VisualizerThemeKind
    public let state: VisualizerFrameState

    public init(style: VisualizerThemeKind, state: VisualizerFrameState) {
        self.style = style
        self.state = state
    }

    public var body: some View {
        ZStack {
            state.palette.deepBackground.swiftUIColor.ignoresSafeArea()
            if let frame = PresentationFrame(state: state) {
                content(for: frame)
            } else {
                VisualEmptyState(
                    quality: state.lyrics?.quality,
                    palette: state.palette,
                    hasTrack: state.playback.track != nil
                )
            }
        }
    }

    @ViewBuilder private func content(for frame: PresentationFrame) -> some View {
        if let route = PresentationRoute(style: style), let family = route.family {
            switch family {
            case .wordLayouts:
                WordLayoutsFamilyView(route: route, frame: frame)
            case .stretchAndImpact:
                StretchImpactFamilyView(route: route, frame: frame)
            case .cameraAndLens:
                CameraLensFamilyView(route: route, frame: frame)
            case .layersAndDepth:
                LayeredTextFamilyView(route: route, frame: frame)
            case .paperAndPrint:
                PaperPrintFamilyView(route: route, frame: frame)
            case .interfacesAndScenes:
                SceneFamilyView(route: route, frame: frame)
            }
        } else {
            VisualEmptyState(quality: frame.quality, palette: frame.palette, hasTrack: true)
        }
    }
}
