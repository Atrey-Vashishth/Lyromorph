import SwiftUI
import LyromorphCore

public struct FloatingLyricsView: View {
    public let state: VisualizerFrameState
    public let config: FloatingLyricsConfig
    public let transport: TransportActions
    public let onToggleClickThrough: () -> Void
    public let onClose: () -> Void

    @State private var isHovered = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    public init(
        state: VisualizerFrameState,
        config: FloatingLyricsConfig,
        transport: TransportActions = TransportActions(),
        onToggleClickThrough: @escaping () -> Void = {},
        onClose: @escaping () -> Void = {}
    ) {
        self.state = state
        self.config = config
        self.transport = transport
        self.onToggleClickThrough = onToggleClickThrough
        self.onClose = onClose
    }

    public var body: some View {
        let artPalette = state.resolvedArtworkPalette
        let activeIndex = state.lyrics.flatMap { LyricsTimeline.activeLine(in: $0, at: state.playback.position) }
        let activeLine = activeIndex.flatMap { idx in
            state.lyrics.flatMap { idx < $0.lines.count ? $0.lines[idx].text : nil }
        }
        let nextLine = activeIndex.flatMap { idx in
            state.lyrics.flatMap { idx + 1 < $0.lines.count ? $0.lines[idx + 1].text : nil }
        }
        let romanized: String? = (state.showRomanization && activeLine != nil)
            ? activeLine.flatMap { LyricRomanizer.romanize($0) }
            : nil
        let translated: String? = (state.showTranslation && activeIndex != nil)
            ? activeIndex.flatMap { state.translatedLines[$0] }
            : nil
        let showControls = !config.clickThrough && (isHovered || voiceOverEnabled)

        VStack(spacing: 3) {
            Text(activeLine ?? state.playback.track?.title ?? "Play something in Apple Music or Spotify")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            if let romanized, !romanized.isEmpty {
                Text(romanized)
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
            }

            if let translated, !translated.isEmpty {
                Text(translated)
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(artPalette.highlight.swiftUIColor.opacity(0.95))
                    .lineLimit(1)
            }

            if let nextLine, !nextLine.isEmpty {
                Text(nextLine)
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(1)
            }

            // Reserve compact control strip height so hover never shifts lyric text vertically.
            HStack(spacing: 4) {
                if showControls {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.45))
                        .padding(.trailing, 4)
                        .accessibilityHidden(true)
                    Button(action: transport.previous) {
                        Image(systemName: "backward.fill")
                            .frame(width: 28, height: 24)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Previous track")
                    Button(action: transport.playPause) {
                        Image(systemName: state.playback.isPlaying ? "pause.fill" : "play.fill")
                            .frame(width: 28, height: 24)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(state.playback.isPlaying ? "Pause" : "Play")
                    Button(action: transport.next) {
                        Image(systemName: "forward.fill")
                            .frame(width: 28, height: 24)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Next track")
                    Divider().frame(height: 12).overlay(.white.opacity(0.2)).padding(.horizontal, 2)
                    Button(action: onToggleClickThrough) {
                        Image(systemName: "lock.open.fill")
                            .frame(width: 28, height: 24)
                            .contentShape(Rectangle())
                    }
                    .help("Lock click-through — turn off via Menu Bar or Settings → Overlays")
                    .accessibilityLabel("Enable click-through")
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .frame(width: 28, height: 24)
                            .contentShape(Rectangle())
                    }
                    .help("Hide Floating Lyrics")
                    .accessibilityLabel("Hide Floating Lyrics")
                }
            }
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.white.opacity(0.9))
            .buttonStyle(.plain)
            .frame(height: config.clickThrough ? 0 : 24)
            .opacity(showControls ? 1 : 0)
            .allowsHitTesting(showControls)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 9)
        .frame(maxWidth: 680)
        .background(
            ZStack {
                Capsule(style: .continuous).fill(.ultraThinMaterial)
                Capsule(style: .continuous).fill(Color(red: 0.04, green: 0.04, blue: 0.045).opacity(0.72))
            }
            .opacity(config.opacity)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(artPalette.accent.swiftUIColor.opacity(0.38), lineWidth: 1)
        )
        .shadow(color: artPalette.primary.swiftUIColor.opacity(0.28), radius: 18, y: 6)
        .onHover { isHovered = $0 }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("floating-lyrics-hud")
    }
}
