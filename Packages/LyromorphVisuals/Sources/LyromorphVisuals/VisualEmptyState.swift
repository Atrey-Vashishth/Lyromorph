import SwiftUI
import LyromorphCore

public enum VisualEmptyStateCopy {
    public static func message(quality: SyncQuality?, hasTrack: Bool) -> String {
        switch quality {
        case .instrumental: "Instrumental"
        case .unsynced: "Lyrics available without timing"
        case nil: hasTrack ? "Waiting for lyrics…" : "Play something in Apple Music or Spotify"
        default: "Waiting for the next phrase"
        }
    }
}

struct VisualEmptyState: View {
    let quality: SyncQuality?
    let palette: ColorPalette
    var hasTrack = false

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                palette.accent.swiftUIColor.opacity(0.32),
                                palette.primary.swiftUIColor.opacity(0.08),
                                .clear
                            ],
                            center: .center,
                            startRadius: 8,
                            endRadius: 56
                        )
                    )
                    .frame(width: 112, height: 112)
                Circle()
                    .fill(Color.black.opacity(0.45))
                    .frame(width: 64, height: 64)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
                    )
                    .shadow(color: .black.opacity(0.28), radius: 12, y: 4)
                Image(systemName: symbolName)
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(.white.opacity(0.92))
            }
            Text(message)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(message)
        .allowsHitTesting(false)
    }

    private var symbolName: String {
        switch quality {
        case .instrumental: "waveform"
        case .unsynced: "text.quote"
        case nil: hasTrack ? "ellipsis.bubble" : "music.note"
        default: "music.note"
        }
    }

    private var message: String {
        VisualEmptyStateCopy.message(quality: quality, hasTrack: hasTrack)
    }
}
