import SwiftUI
import LyromorphCore

public struct MessagesMapThemeView: VisualizerTheme {
    public let id = "messages-map"
    public let displayName = "Messages + Map"
    public let state: VisualizerFrameState

    public init(state: VisualizerFrameState) { self.state = state }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            if let lyrics = state.lyrics, !lyrics.lines.isEmpty {
                let position = state.playback.position
                let visible = lyrics.lines.indices.filter { lyrics.lines[$0].start <= position + 0.02 }.suffix(6)
                let liveMaps = MapMountBudget.liveMapIDs(for: visible.compactMap { landmarkCue(for: $0, lyrics: lyrics) != nil ? "\($0)" : nil })
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(visible), id: \.self) { lineIndex in
                                let line = lyrics.lines[lineIndex]
                                VStack(alignment: lineIndex.isMultiple(of: 2) ? .trailing : .leading, spacing: 8) {
                                    NativeMessageBubble(
                                        text: line.text,
                                        isOutgoing: lineIndex.isMultiple(of: 2),
                                        accentColor: state.palette.primary.swiftUIColor,
                                        typography: state.typography
                                    )
                                    if let landmark = landmarkCue(for: lineIndex, lyrics: lyrics) {
                                        NativeLandmarkSlot(
                                            landmark: landmark,
                                            isLive: liveMaps.contains("\(lineIndex)"),
                                            allowsMotion: state.allowsAmbientMotion
                                        )
                                    }
                                }
                                .frame(maxWidth: 520, alignment: lineIndex.isMultiple(of: 2) ? .trailing : .leading)
                                .frame(maxWidth: .infinity, alignment: lineIndex.isMultiple(of: 2) ? .trailing : .leading)
                                .id(lineIndex)
                            }
                            if showsTypingIndicator(lyrics) {
                                TypingIndicatorBubble(allowsMotion: state.allowsAmbientMotion)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(.horizontal, 28)
                        .padding(.top, state.showsClock ? 150 : 44)
                        .padding(.bottom, 60)
                    }
                    .onChange(of: visible.last) { _, newValue in
                        guard let newValue else { return }
                        if state.allowsAmbientMotion {
                            withAnimation(.smooth(duration: 0.45)) { proxy.scrollTo(newValue, anchor: .bottom) }
                        } else {
                            proxy.scrollTo(newValue, anchor: .bottom)
                        }
                    }
                }
            } else if state.lyrics?.quality == .instrumental,
                      let landmark = state.enrichment?.cues.compactMap(\.landmark).first {
                VStack(spacing: 24) {
                    LandmarkSceneCard(landmark: landmark, allowsMotion: state.allowsAmbientMotion)
                        .frame(maxWidth: 560)
                    VisualEmptyState(quality: .instrumental, palette: state.palette)
                }
                .padding(32)
            } else {
                VisualEmptyState(quality: state.lyrics?.quality, palette: state.palette, hasTrack: state.playback.track != nil)
            }
        }
        .id(state.playback.track?.persistentID)
    }

    private func landmarkCue(for line: Int, lyrics: TimedTrackLyrics) -> LandmarkCue? {
        if let landmark = state.enrichment?.cues.first(where: { $0.lineIndex == line })?.landmark { return landmark }
        if lyrics.quality == .instrumental { return state.enrichment?.cues.first?.landmark }
        return nil
    }

    private func showsTypingIndicator(_ lyrics: TimedTrackLyrics) -> Bool {
        guard let next = LyricsTimeline.upcomingLine(in: lyrics, at: state.playback.position) else { return false }
        let delta = lyrics.lines[next].start - state.playback.position
        return delta > 0 && delta <= 1.6
    }
}

private struct TypingIndicatorBubble: View {
    let allowsMotion: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !allowsMotion)) { context in
            let phase = allowsMotion ? Int(context.date.timeIntervalSinceReferenceDate * 4) % 3 : 0
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(.white.opacity(index == phase ? 0.9 : 0.35))
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 15)
            .background(Color(red: 0.149, green: 0.149, blue: 0.161), in: Capsule())
        }
    }
}

#if DEBUG
#Preview("Messages + Map") {
    MessagesMapThemeView(state: .previewFastVocals)
        .frame(width: 1_000, height: 750)
}
#endif
