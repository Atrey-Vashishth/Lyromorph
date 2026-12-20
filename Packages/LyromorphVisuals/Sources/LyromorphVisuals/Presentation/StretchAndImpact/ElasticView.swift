import SwiftUI

struct ElasticView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        HStack(spacing: fontSize * 0.22) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                Text(word.text)
                    .opacity(frame.allowsAmbientMotion ? 0.4 + word.revealProgress * 0.6 : 1)
                    .scaleEffect(frame.allowsAmbientMotion ? StretchImpactEngine.elasticScale(progress: word.revealProgress) : 1)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .heavy, choice: frame.typography.font))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.74)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.55,
            maximum: 64,
            verticalScale: 1.35,
            typography: frame.typography
        )
    }
}
