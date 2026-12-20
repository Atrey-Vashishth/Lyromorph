import SwiftUI

struct RecoilView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 16)
        HStack(spacing: fontSize * 0.24) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                let direction = index.isMultiple(of: 2) ? 1.0 : -1.0
                Text(word.text)
                    .opacity(frame.allowsAmbientMotion ? min(1, word.revealProgress * 3) : 1)
                    .offset(x: frame.allowsAmbientMotion ? direction * StretchImpactEngine.recoilOffset(progress: word.revealProgress, width: frame.viewport.width) : 0)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .black, choice: frame.typography.font))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.9)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.6,
            maximum: 66,
            typography: frame.typography
        )
    }
}
