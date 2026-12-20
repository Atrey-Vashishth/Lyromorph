import SwiftUI
import LyromorphCore

struct MailStyleView: View {
    nonisolated static let maximumRows = 6

    nonisolated static func visibleLineIndices(total: Int, activeLine: Int) -> [Int] {
        guard total > 0 else { return [] }
        let clampedActive = min(max(0, activeLine), total - 1)
        let start = max(0, clampedActive - (maximumRows - 1))
        return Array(start...clampedActive)
    }

    let frame: PresentationFrame

    var body: some View {
        let indices = Self.visibleLineIndices(total: frame.lyrics.lines.count, activeLine: frame.lineIndex)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("Inbox", systemImage: "envelope.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(frame.palette.primary.swiftUIColor)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer()
                Text(indices.count == 1 ? "1 message" : "\(indices.count) messages")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            Divider().overlay(.white.opacity(0.12))

            ForEach(indices.reversed(), id: \.self) { index in
                let line = frame.lyrics.lines[index]
                let isActive = index == frame.lineIndex
                HStack(alignment: .top, spacing: 12) {
                    Circle()
                        .fill(isActive ? frame.palette.highlight.swiftUIColor : .clear)
                        .frame(width: 8, height: 8)
                        .padding(.top, 7)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(isActive ? "Now Playing" : "Lyric \(index + 1)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(isActive ? frame.palette.accent.swiftUIColor : .white.opacity(0.55))
                            Spacer()
                            Text(formattedTimestamp(line.start))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.4))
                        }
                        Text(line.text)
                            .font(TypographyResolver.font(points: isActive ? 17 : 15, weight: isActive ? .semibold : .regular, settings: frame.typography))
                            .foregroundStyle(isActive ? .white : .white.opacity(0.68))
                            .lineLimit(2)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .background(isActive ? frame.palette.primary.swiftUIColor.opacity(0.12) : .clear)
                if index != indices.first {
                    Divider().overlay(.white.opacity(0.08)).padding(.leading, 38)
                }
            }
        }
        .frame(maxWidth: min(680, frame.viewport.width * 0.88))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private func formattedTimestamp(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
