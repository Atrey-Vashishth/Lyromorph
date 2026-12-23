import SwiftUI
import LyromorphCore

public struct UnsyncedLyricsView: View {
    public let lyrics: TimedTrackLyrics
    public let state: VisualizerFrameState

    public init(lyrics: TimedTrackLyrics, state: VisualizerFrameState) {
        self.lyrics = lyrics
        self.state = state
    }

    public var body: some View {
        let topPad = max(60.0, CGFloat(state.safeArea.top) + 48.0)
        let bottomPad = max(120.0, CGFloat(state.safeArea.bottom) + 96.0)
        let bodySize = TypographyResolver.scaled(22.0, settings: state.typography)

        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 16) {
                Text("Lyrics · Unsynced")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.68))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule(style: .continuous).fill(.white.opacity(0.12)))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(state.resolvedArtworkPalette.accent.swiftUIColor.opacity(0.28), lineWidth: 0.75)
                    )
                    .accessibilityIdentifier("unsynced-lyrics-badge")

                ForEach(Array(lyrics.lines.enumerated()), id: \.offset) { index, line in
                    VStack(spacing: 4) {
                        Text(line.text)
                            .font(TypographyResolver.fittedFont(points: bodySize, weight: .semibold, choice: state.typography.font))
                            .foregroundStyle(.white.opacity(0.92))
                            .multilineTextAlignment(.center)
                        if state.showRomanization, let romanized = LyricRomanizer.romanize(line.text) {
                            Text(romanized)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.64))
                                .multilineTextAlignment(.center)
                        }
                        if state.showTranslation, let translated = state.translatedLines[index], !translated.isEmpty {
                            Text(translated)
                                .font(.system(size: 13.5, weight: .medium, design: .rounded))
                                .foregroundStyle(state.resolvedArtworkPalette.highlight.swiftUIColor.opacity(0.92))
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: min(720.0, max(240.0, CGFloat(state.viewport.width) * 0.84)))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.top, topPad)
            .padding(.bottom, bottomPad)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("unsynced-lyrics-view")
    }
}
