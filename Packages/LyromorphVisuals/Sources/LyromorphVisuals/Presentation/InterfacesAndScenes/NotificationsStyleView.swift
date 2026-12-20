import SwiftUI
import LyromorphCore

struct NotificationsStyleView: View {
    nonisolated static let maximumBanners = 4

    nonisolated static func visibleLineIndices(total: Int, activeLine: Int) -> [Int] {
        guard total > 0 else { return [] }
        let clampedActive = min(max(0, activeLine), total - 1)
        let start = max(0, clampedActive - (maximumBanners - 1))
        return Array(start...clampedActive)
    }

    let frame: PresentationFrame

    var body: some View {
        let indices = Self.visibleLineIndices(total: frame.lyrics.lines.count, activeLine: frame.lineIndex)
        VStack(spacing: 10) {
            ForEach(indices, id: \.self) { index in
                let line = frame.lyrics.lines[index]
                let isActive = index == frame.lineIndex
                let symbol = NativeExpressiveBadge.symbolName(for: line.text) ?? "music.note"
                HStack(spacing: 12) {
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(isActive ? frame.palette.highlight.swiftUIColor : frame.palette.accent.swiftUIColor)
                        .frame(width: 34, height: 34)
                        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("Lyromorph")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.65))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                            Spacer()
                            Text(isActive ? "now" : formattedOffset(line.start - frame.playbackPosition))
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.45))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        Text(line.text)
                            .font(TypographyResolver.font(points: isActive ? 17 : 15, weight: isActive ? .semibold : .regular, settings: frame.typography))
                            .foregroundStyle(.white.opacity(isActive ? 1 : 0.78))
                            .lineLimit(2)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(isActive ? frame.palette.accent.swiftUIColor.opacity(0.4) : .white.opacity(0.12), lineWidth: 1)
                )
                .scaleEffect(isActive ? 1 : 0.96)
                .opacity(isActive ? 1 : 0.78)
            }
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: min(560, frame.viewport.width * 0.88))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private func formattedOffset(_ delta: TimeInterval) -> String {
        let secs = max(1, Int(abs(delta)))
        return "\(secs)s ago"
    }
}
