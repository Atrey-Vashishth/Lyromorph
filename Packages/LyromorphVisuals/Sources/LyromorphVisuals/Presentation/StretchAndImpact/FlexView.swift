import SwiftUI

struct FlexView: View {
    let frame: PresentationFrame

    var body: some View {
        let indices = StretchImpactEngine.flexLineIndices(
            active: frame.lineIndex,
            lineCount: frame.lyrics.lines.count
        )
        VStack(spacing: 18) {
            ForEach(indices, id: \.self) { index in
                let isActive = index == frame.lineIndex
                Text(isActive ? activeText : frame.lyrics.lines[index].text)
                    .font(TypographyResolver.fittedFont(
                        points: isActive ? fontSize : fontSize * 0.48,
                        weight: isActive ? .heavy : .medium,
                        choice: frame.typography.font
                    ))
                    .foregroundStyle(isActive ? .white : .white.opacity(0.38))
                    .scaleEffect(x: isActive && frame.allowsAmbientMotion ? activeStretch : 1, y: 1)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.25)
        .frame(maxWidth: frame.viewport.width * 0.88, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var activeText: String {
        WordLayoutEngine.visibleWords(count: frame.words.count)
            .map { frame.words[$0].text }
            .joined(separator: " ")
    }

    private var activeStretch: Double {
        let progress = frame.words.last?.revealProgress ?? 1
        return 1 + 0.22 * sin(progress * .pi)
    }

    private var fontSize: CGFloat {
        let base = min(56, max(18, frame.viewport.height / 9))
        return min(max(14, frame.viewport.height * 0.2), TypographyResolver.scaled(base, settings: frame.typography))
    }
}
