import SwiftUI
import LyromorphCore

public struct KaraokeLyricsSheetView: View {
    public let state: VisualizerFrameState
    public let onSeek: @MainActor (TimeInterval) -> Void

    @State private var hoveredIndex: Int?
    @State private var lastManualScrollAt: Date?

    public init(
        state: VisualizerFrameState,
        onSeek: @escaping @MainActor (TimeInterval) -> Void
    ) {
        self.state = state
        self.onSeek = onSeek
    }

    public var body: some View {
        let artPalette = state.resolvedArtworkPalette
        Group {
            if let lyrics = state.lyrics, !lyrics.lines.isEmpty, lyrics.quality != .instrumental {
                if lyrics.quality == .unsynced {
                    UnsyncedLyricsView(lyrics: lyrics, state: state)
                } else {
                    syncedList(lyrics: lyrics, artPalette: artPalette)
                }
            } else {
                VisualEmptyState(
                    quality: state.lyrics?.quality,
                    palette: artPalette,
                    hasTrack: state.playback.track != nil
                )
            }
        }
    }

    private func syncedList(lyrics: TimedTrackLyrics, artPalette: ColorPalette) -> some View {
        let activeIndex = LyricsTimeline.activeLine(in: lyrics, at: state.playback.position)
        let fontSize = TypographyResolver.scaled(26.0, settings: state.typography)

        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 18) {
                    Color.clear.frame(height: 64)
                    ForEach(Array(lyrics.lines.enumerated()), id: \.offset) { index, line in
                        let isActive = index == activeIndex
                        let isPast = activeIndex.map { index < $0 } ?? (state.playback.position > line.end)
                        let isHovered = hoveredIndex == index
                        Button {
                            onSeek(line.start)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(line.text)
                                    .font(TypographyResolver.fittedFont(
                                        points: isActive ? fontSize * 1.12 : fontSize * 0.92,
                                        weight: isActive ? .bold : .semibold,
                                        choice: state.typography.font
                                    ))
                                    .foregroundStyle(lineColor(isActive: isActive, isPast: isPast, isHovered: isHovered))
                                    .multilineTextAlignment(.leading)
                                    .shadow(
                                        color: isActive ? artPalette.accent.swiftUIColor.opacity(0.45) : .clear,
                                        radius: isActive ? 14 : 0
                                    )

                                if state.showRomanization, let romanized = LyricRomanizer.romanize(line.text) {
                                    Text(romanized)
                                        .font(.system(size: 13.5, weight: .medium, design: .rounded))
                                        .foregroundStyle(.white.opacity(isActive ? 0.84 : 0.62))
                                        .multilineTextAlignment(.leading)
                                }

                                if state.showTranslation, let translated = state.translatedLines[index], !translated.isEmpty {
                                    Text(translated)
                                        .font(.system(size: 14, weight: .medium, design: .rounded))
                                        .foregroundStyle(artPalette.highlight.swiftUIColor.opacity(isActive ? 0.96 : 0.64))
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isHovered ? .white.opacity(0.08) : (isActive ? artPalette.primary.swiftUIColor.opacity(0.10) : .clear))
                            )
                            .contentShape(Rectangle())
                            .scaleEffect(isActive && state.allowsAmbientMotion ? 1.02 : 1.0, anchor: .leading)
                            .animation(state.allowsAmbientMotion ? .easeOut(duration: 0.22) : nil, value: isActive)
                        }
                        .buttonStyle(.plain)
                        .id(index)
                        .onHover { inside in
                            hoveredIndex = inside ? index : (hoveredIndex == index ? nil : hoveredIndex)
                        }
                        .accessibilityLabel(line.text)
                        .accessibilityHint("Seek to \(formatPlaybackTime(line.start))")
                        .accessibilityAddTraits(isActive ? [.isSelected] : [])
                    }
                    Color.clear.frame(height: 140)
                }
                .padding(.horizontal, 28)
                .frame(maxWidth: min(760, max(280, state.viewport.width * 0.90)))
                .frame(maxWidth: .infinity)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 8).onChanged { _ in
                    lastManualScrollAt = Date()
                }
            )
            .onChange(of: activeIndex) { _, newIndex in
                guard let newIndex else { return }
                if let lastScroll = lastManualScrollAt, Date().timeIntervalSince(lastScroll) < 4.0 {
                    return
                }
                if state.allowsAmbientMotion {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        proxy.scrollTo(newIndex, anchor: .center)
                    }
                } else {
                    proxy.scrollTo(newIndex, anchor: .center)
                }
            }
            .onAppear {
                if let activeIndex {
                    proxy.scrollTo(activeIndex, anchor: .center)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("karaoke-lyrics-sheet")
    }

    private func lineColor(isActive: Bool, isPast: Bool, isHovered: Bool) -> Color {
        if isActive { return .white }
        if isHovered { return .white.opacity(0.92) }
        return isPast ? .white.opacity(0.54) : .white.opacity(0.68)
    }
}
