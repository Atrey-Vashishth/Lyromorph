import SwiftUI
import LyromorphCore

public enum VisualEmptyStateCopy {
    public static func message(quality: SyncQuality?, hasTrack: Bool) -> String {
        switch quality {
        case .instrumental: "Instrumental"
        case .unsynced: "Lyrics available without timing"
        case nil: hasTrack ? "Waiting for lyrics…" : "Play something in Apple Music"
        default: "Waiting for the next phrase"
        }
    }
}

struct VisualEmptyState: View {
    let quality: SyncQuality?
    let palette: ColorPalette
    var hasTrack = false

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: quality == .instrumental ? "waveform" : "music.note")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(palette.accent.swiftUIColor)
            Text(message)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
        }
        .allowsHitTesting(false)
    }

    private var message: String {
        VisualEmptyStateCopy.message(quality: quality, hasTrack: hasTrack)
    }
}
