import SwiftUI

struct WarpView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
        HStack(spacing: fontSize * 0.3) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                let scale = frame.allowsAmbientMotion ? StretchImpactEngine.warpScale(progress: word.revealProgress) : 1
                Text(word.text)
                    .scaleEffect(x: scale, y: 1 + (scale - 1) * 0.6)
                    .rotation3DEffect(
                        .degrees(frame.allowsAmbientMotion ? (index.isMultiple(of: 2) ? 12 : -12) * (scale - 1) : 0),
                        axis: (x: 0, y: 1, z: 0)
                    )
                    .offset(y: frame.allowsAmbientMotion ? Double(index % 3 - 1) * 16 * (scale - 1) : 0)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .heavy, choice: frame.typography.font))
        .foregroundStyle(.white)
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
            maximum: 56,
            verticalScale: 1.6,
            typography: frame.typography
        )
    }
}
