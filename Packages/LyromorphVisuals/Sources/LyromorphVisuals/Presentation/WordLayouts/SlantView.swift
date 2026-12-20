import SwiftUI

struct SlantView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        HStack(spacing: fontSize * 0.24) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                Text(WordLayoutEngine.slantVisibleCharacters(word.text, progress: word.revealProgress))
                    .rotationEffect(.degrees(frame.allowsAmbientMotion ? -8 : 0))
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .bold, choice: frame.typography.font))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.25)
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
            maximum: 64,
            typography: frame.typography
        )
    }
}
