import SwiftUI

struct ShipView: View {
    let frame: PresentationFrame

    var body: some View {
        HStack(spacing: fontSize * 0.22) {
            ForEach(frame.words.indices, id: \.self) { index in
                let word = frame.words[index]
                let reveal = WordLayoutEngine.shipReveal(
                    progress: word.revealProgress,
                    allowsMotion: frame.allowsAmbientMotion
                )
                Text(word.text)
                    .opacity(reveal.opacity)
                    .offset(y: reveal.offset)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .bold, choice: frame.typography.font))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.88)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.65,
            maximum: 72,
            typography: frame.typography
        )
    }
}
