import SwiftUI
import LyromorphCore

public struct MiniPlayerPillView: View {
    public let state: VisualizerFrameState
    public let transport: TransportActions
    public let onExpand: () -> Void
    public let onClose: () -> Void

    @State private var isHovered = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    public init(
        state: VisualizerFrameState,
        transport: TransportActions = TransportActions(),
        onExpand: @escaping () -> Void = {},
        onClose: @escaping () -> Void = {}
    ) {
        self.state = state
        self.transport = transport
        self.onExpand = onExpand
        self.onClose = onClose
    }

    public var body: some View {
        let artPalette = state.resolvedArtworkPalette
        let activeLine = state.lyrics.flatMap { lyrics -> String? in
            guard let index = LyricsTimeline.activeLine(in: lyrics, at: state.playback.position),
                  index < lyrics.lines.count else { return nil }
            return lyrics.lines[index].text
        }
        let showControls = isHovered || voiceOverEnabled

        ZStack {
            HStack(spacing: 10) {
                Group {
                    if let image = ArtworkImageCache.image(for: state.playback.track) {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        ZStack {
                            artPalette.primary.swiftUIColor.opacity(0.55)
                            Image(systemName: "music.note")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text(state.playback.track?.title ?? "Nothing Playing")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(activeLine ?? state.playback.track?.artist ?? "Lyromorph")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                miniSpectrumBars(accent: artPalette.accent.swiftUIColor)
                    .opacity(showControls ? 0 : 1)
                    .accessibilityHidden(true)
            }

            if showControls {
                HStack(spacing: 4) {
                    Spacer()
                    HStack(spacing: 2) {
                        Button(action: transport.previous) {
                            Image(systemName: "backward.fill")
                                .frame(width: 28, height: 28)
                                .contentShape(Circle())
                        }
                        .accessibilityLabel("Previous track")
                        Button(action: transport.playPause) {
                            Image(systemName: state.playback.isPlaying ? "pause.fill" : "play.fill")
                                .frame(width: 28, height: 28)
                                .contentShape(Circle())
                        }
                        .accessibilityLabel(state.playback.isPlaying ? "Pause" : "Play")
                        Button(action: transport.next) {
                            Image(systemName: "forward.fill")
                                .frame(width: 28, height: 28)
                                .contentShape(Circle())
                        }
                        .accessibilityLabel("Next track")
                        Button(action: onExpand) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .frame(width: 28, height: 28)
                                .contentShape(Circle())
                        }
                        .help("Open Lyromorph Player")
                        .accessibilityLabel("Expand player")
                        Button(action: onClose) {
                            Image(systemName: "xmark")
                                .frame(width: 28, height: 28)
                                .contentShape(Circle())
                        }
                        .help("Hide Mini-Player")
                        .accessibilityLabel("Hide Mini-Player")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.95))
                    .buttonStyle(.plain)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.86), in: Capsule(style: .continuous))
                    .overlay(Capsule(style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 0.75))
                }
                .padding(.trailing, 4)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 8)
        .frame(width: 320, height: 48)
        .background(
            ZStack {
                Capsule(style: .continuous).fill(.ultraThinMaterial)
                Capsule(style: .continuous).fill(Color(red: 0.04, green: 0.04, blue: 0.045).opacity(0.82))
            }
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(artPalette.accent.swiftUIColor.opacity(0.32), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.36), radius: 14, y: 5)
        .onHover { isHovered = $0 }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mini-player-pill")
    }

    private func miniSpectrumBars(accent: Color) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                let raw: Float = {
                    if !state.audio.isFallbackAmbient, state.audio.spectrumBands.count >= 5 {
                        return state.audio.spectrumBands[index * (state.audio.spectrumBands.count / 5)]
                    }
                    return state.playback.isPlaying ? Float(0.3 + 0.35 * Double((index + 1) % 3)) : 0.14
                }()
                let clamped = CGFloat(min(1, max(0.14, raw)))
                Capsule(style: .continuous)
                    .fill(accent.opacity(state.playback.isPlaying ? 0.92 : 0.42))
                    .frame(width: 3, height: 6 + clamped * 16)
            }
        }
        .frame(width: 24, height: 22)
    }
}
