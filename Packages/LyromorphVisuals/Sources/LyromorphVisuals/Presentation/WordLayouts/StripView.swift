import SwiftUI
import LyromorphCore

struct StripView: View {
    enum LayoutAxis: Equatable, Sendable {
        case horizontal
        case vertical
    }

    nonisolated static func layoutAxis(for viewport: ViewportSize) -> LayoutAxis {
        viewport.height > viewport.width ? .vertical : .horizontal
    }

    let frame: PresentationFrame

    var body: some View {
        let axis = Self.layoutAxis(for: frame.viewport)
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 14)

        Group {
            if axis == .horizontal {
                HStack(spacing: max(8, fontSize * 0.24)) {
                    stripItems(indices: visibleWords)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 16)
                .background(.white.opacity(0.06), in: Capsule())
                .overlay(Capsule().stroke(frame.palette.accent.swiftUIColor.opacity(0.28), lineWidth: 1))
            } else {
                VStack(spacing: max(6, fontSize * 0.16)) {
                    stripItems(indices: visibleWords)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 24)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(frame.palette.accent.swiftUIColor.opacity(0.28), lineWidth: 1))
            }
        }
        .frame(maxWidth: frame.viewport.width * 0.92, maxHeight: frame.viewport.height * 0.88)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    @ViewBuilder
    private func stripItems(indices: [Int]) -> some View {
        ForEach(indices, id: \.self) { index in
            let word = frame.words[index]
            let isActive = index == indices.last
            Text(word.text)
                .font(TypographyResolver.fittedFont(points: fontSize, weight: isActive ? .bold : .medium, choice: frame.typography.font))
                .foregroundStyle(isActive ? frame.palette.highlight.swiftUIColor : .white.opacity(0.66))
                .lineLimit(1)
                .minimumScaleFactor(0.25)
                .padding(.horizontal, isActive ? 10 : 4)
                .padding(.vertical, isActive ? 4 : 2)
                .background {
                    if isActive {
                        Capsule().fill(frame.palette.primary.swiftUIColor.opacity(0.26))
                    }
                }
                .opacity(frame.allowsAmbientMotion ? (isActive ? 0.55 + word.revealProgress * 0.45 : 0.65) : 1)
        }
    }

    private var fontSize: CGFloat {
        let axis = Self.layoutAxis(for: frame.viewport)
        let characterCount = axis == .horizontal ? max(1, frame.lineText.count) : max(1, frame.words.map(\.text.count).max() ?? 1)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: axis == .horizontal ? 1.55 : 0.95,
            maximum: axis == .horizontal ? 48 : 38,
            verticalScale: axis == .horizontal ? 1.5 : CGFloat(max(2, min(14, frame.words.count))) * 0.72,
            typography: frame.typography
        )
    }
}
