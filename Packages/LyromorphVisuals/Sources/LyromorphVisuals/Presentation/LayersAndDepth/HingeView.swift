import SwiftUI

struct HingeView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
        HStack(spacing: fontSize * 0.16) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                let direction = index.isMultiple(of: 2) ? 1.0 : -1.0
                Text(word.text)
                    .foregroundStyle(index == visibleWords.last ? frame.palette.highlight.swiftUIColor : .white)
                    .opacity(frame.allowsAmbientMotion ? 0.45 + word.revealProgress * 0.55 : 1)
                    .rotation3DEffect(
                        .degrees(frame.allowsAmbientMotion
                            ? LayeredTextEngine.hingeAngle(progress: word.revealProgress) * direction
                            : 0),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.55
                    )
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .bold, choice: frame.typography.font))
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.86, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.5,
            maximum: 60,
            typography: frame.typography
        )
    }
}
