import AppKit
import SwiftUI
import LyromorphCore

struct CutsceneView: View {
    let frame: PresentationFrame
    @State private var artworkCache = SceneArtworkCache()

    var body: some View {
        let landmark = currentLandmark
        let scene = frame.allowsAmbientMotion
            ? SceneEngine.cutsceneScene(
                position: frame.playbackPosition,
                hasArtwork: frame.artworkData != nil,
                hasLandmark: landmark != nil
            )
            : .lyrics
        ZStack {
            switch scene {
            case .lyrics:
                SceneLyricView(frame: frame)
            case .artwork:
                CutsceneArtworkView(frame: frame, cache: artworkCache)
            case .map:
                if let landmark {
                    LandmarkSceneCard(landmark: landmark, allowsMotion: frame.allowsAmbientMotion)
                        .id(landmark)
                        .frame(maxWidth: 560)
                        .padding(28)
                } else {
                    SceneLyricView(frame: frame)
                }
            case .messages:
                SceneMessageBubble(isOutgoing: true, palette: frame.palette, typography: frame.typography) {
                    Text(frame.lineText)
                }
                .padding(28)
            }
        }
        .frame(maxWidth: frame.viewport.width * 0.9, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .id(frame.trackID)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var currentLandmark: LandmarkCue? {
        if let landmark = frame.enrichment?.cues.first(where: { $0.lineIndex == frame.lineIndex })?.landmark {
            return landmark
        }
        return frame.enrichment?.cues.first(where: { $0.landmark != nil })?.landmark
    }
}

private struct CutsceneArtworkView: View {
    let frame: PresentationFrame
    let cache: SceneArtworkCache

    var body: some View {
        if let artwork = cache.image(trackID: frame.trackID, artworkData: frame.artworkData) {
            artworkScene(artwork)
        } else {
            SceneLyricView(frame: frame)
        }
    }

    private func artworkScene(_ artwork: NSImage) -> some View {
        Image(nsImage: artwork)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: artworkSide, height: artworkSide)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(alignment: .bottomLeading) {
                Text(frame.lineText)
                    .font(TypographyResolver.font(points: 17, weight: .semibold, settings: frame.typography))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .padding(12)
                    .background(.regularMaterial, in: Capsule())
                    .padding(16)
            }
    }

    private var artworkSide: CGFloat {
        min(430, max(1, min(frame.viewport.width, frame.viewport.height) * 0.62))
    }
}

@MainActor
final class SceneArtworkCache {
    private struct Key: Hashable {
        let trackID: String
        let artworkData: Data
    }

    private let decoder: (Data) -> NSImage?
    private var cachedKey: Key?
    private var cachedImage: NSImage?

    init(decoder: @escaping (Data) -> NSImage? = { NSImage(data: $0) }) {
        self.decoder = decoder
    }

    func image(trackID: String, artworkData: Data?) -> NSImage? {
        guard let artworkData else {
            cachedKey = nil
            cachedImage = nil
            return nil
        }
        let key = Key(trackID: trackID, artworkData: artworkData)
        guard key != cachedKey else { return cachedImage }

        cachedKey = key
        cachedImage = decoder(artworkData)
        return cachedImage
    }
}
