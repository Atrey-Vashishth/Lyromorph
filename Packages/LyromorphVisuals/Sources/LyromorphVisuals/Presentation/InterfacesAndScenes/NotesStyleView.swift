import SwiftUI
import LyromorphCore

struct NotesStyleView: View {
    nonisolated static let maximumLines = 10

    nonisolated static func visibleLineIndices(total: Int, activeLine: Int) -> [Int] {
        guard total > 0 else { return [] }
        let clampedActive = min(max(0, activeLine), total - 1)
        let start = max(0, clampedActive - (maximumLines - 1))
        return Array(start...clampedActive)
    }

    let frame: PresentationFrame

    var body: some View {
        let indices = Self.visibleLineIndices(total: frame.lyrics.lines.count, activeLine: frame.lineIndex)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("Notes", systemImage: "note.text")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(frame.palette.accent.swiftUIColor)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer()
                Text(frame.lyrics.lines.count > 0 ? "Line \(frame.lineIndex + 1)" : "")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.bottom, 12)
            Divider().overlay(.white.opacity(0.14))

            VStack(alignment: .leading, spacing: 8) {
                ForEach(indices, id: \.self) { index in
                    let isActive = index == frame.lineIndex
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(isActive ? frame.palette.highlight.swiftUIColor : .clear)
                            .frame(width: 3, height: 18)
                        Text(frame.lyrics.lines[index].text)
                            .font(TypographyResolver.font(points: isActive ? 20 : 16, weight: isActive ? .semibold : .regular, settings: frame.typography))
                            .foregroundStyle(isActive ? .white : .white.opacity(0.55))
                            .lineLimit(2)
                    }
                }
            }
            .padding(.top, 14)
        }
        .padding(24)
        .frame(maxWidth: min(680, frame.viewport.width * 0.88), alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }
}
