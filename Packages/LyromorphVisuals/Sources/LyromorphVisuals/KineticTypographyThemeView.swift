import SwiftUI
import LyromorphCore

public struct KineticTypographyThemeView: VisualizerTheme {
    public let id = "kinetic-typography"
    public let displayName = "Kinetic Typography"
    public let state: VisualizerFrameState

    public init(state: VisualizerFrameState) { self.state = state }

    public var body: some View {
        ZStack {
            if let lyrics = state.lyrics, let index = LyricsTimeline.activeLine(in: lyrics, at: state.playback.position) {
                let line = lyrics.lines[index]
                let visible = line.words.indices.filter { line.words[$0].start <= state.playback.position + 0.025 }
                VStack(spacing: -4) {
                    ForEach(visible, id: \.self) { wordIndex in
                        let word = line.words[wordIndex]
                        let active = wordIndex == visible.last
                        HStack(spacing: 12) {
                            Text(word.text)
                                .foregroundStyle(active ? .white : .white.opacity(0.58))
                            if let emoji = emoji(for: index, wordIndex: wordIndex), active {
                                Text(emoji)
                                    .rotationEffect(.degrees(active ? -6 : 0))
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .font(TypographyResolver.fittedFont(points: fontSize(for: line), weight: .heavy, choice: state.typography.font))
                        .tracking(-2)
                        .minimumScaleFactor(0.45)
                        .lineLimit(1)
                        .scaleEffect(active && state.allowsAmbientMotion ? 1 + CGFloat(state.audio.onsetPulse) * 0.055 : active ? 1 : 0.92)
                        .shadow(color: active ? state.palette.highlight.swiftUIColor.opacity(0.35) : .clear, radius: 24)
                        .animation(state.allowsAmbientMotion ? .spring(response: 0.28, dampingFraction: 0.62) : nil, value: active)
                        .id(wordIndex)
                    }
                }
                .padding(.horizontal, 40)
                .frame(maxWidth: state.viewport.width * 0.9)
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            } else {
                VisualEmptyState(quality: state.lyrics?.quality, palette: state.resolvedArtworkPalette, hasTrack: state.playback.track != nil)
            }
        }
    }

    private func fontSize(for line: TimedLine) -> CGFloat {
        let count = max(1, line.words.count)
        let byHeight = state.viewport.height / (Double(count) * 1.22 + 1)
        let longest = line.words.map(\.text.count).max() ?? 8
        let byWidth = state.viewport.width / Double(max(5, longest)) * 1.25
        let viewportLimit = max(16, min(byHeight, byWidth))
        let base = min(104, max(28, viewportLimit))
        let scaled = TypographyResolver.scaled(base, settings: state.typography)
        return min(viewportLimit, max(16, scaled))
    }

    private func emoji(for line: Int, wordIndex: Int) -> String? {
        state.enrichment?.cues.first { $0.lineIndex == line && $0.wordIndex == wordIndex }?.emoji
    }
}

#if DEBUG
#Preview("Kinetic Typography") {
    KineticTypographyThemeView(state: .previewFastVocals)
        .frame(width: 1_200, height: 750)
}
#endif
