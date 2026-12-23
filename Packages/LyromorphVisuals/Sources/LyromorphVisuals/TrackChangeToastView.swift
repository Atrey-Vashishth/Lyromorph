import SwiftUI
import LyromorphCore

public struct TrackChangeToastView: View {
    public let track: TrackMetadata
    public let palette: ColorPalette

    public init(track: TrackMetadata, palette: ColorPalette) {
        self.track = track
        self.palette = palette
    }

    public var body: some View {
        HStack(spacing: 12) {
            Group {
                if let image = ArtworkImageCache.image(for: track) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    ZStack {
                        palette.primary.swiftUIColor.opacity(0.6)
                        Image(systemName: "music.note")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 0.75)
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("NOW PLAYING")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(0.6)
                    .foregroundStyle(palette.highlight.swiftUIColor.opacity(0.95))
                Text(track.title)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(track.artist)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(width: 300, height: 64)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 0.04, green: 0.04, blue: 0.045).opacity(0.78))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(palette.accent.swiftUIColor.opacity(0.42), lineWidth: 1)
        )
        .shadow(color: palette.primary.swiftUIColor.opacity(0.3), radius: 16, y: 6)
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Now playing \(track.title) by \(track.artist)")
    }
}
