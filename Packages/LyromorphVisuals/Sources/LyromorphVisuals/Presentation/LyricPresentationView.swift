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
        if let route = PresentationRoute(style: style) {
            PresentationRenderer.view(for: route, frame: frame)
        } else {
            VisualEmptyState(quality: frame.quality, palette: frame.palette, hasTrack: true)
        }
    }
}
