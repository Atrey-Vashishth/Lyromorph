import SwiftUI

struct ReelView: View {
    let frame: PresentationFrame

    var body: some View {
        let indices = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
        VStack(alignment: .leading, spacing: 5) {
            ForEach(indices, id: \.self) { index in
                let word = frame.words[index]
                Text(word.text)
                    .foregroundStyle(index == indices.last ? .white : .white.opacity(0.42))
                    .opacity(frame.allowsAmbientMotion ? 0.35 + word.revealProgress * 0.65 : 1)
                    .offset(y: frame.allowsAmbientMotion ? (1 - word.revealProgress) * 22 : 0)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .bold, choice: frame.typography.font))
        .lineLimit(1)
        .minimumScaleFactor(0.3)
        .frame(
            width: frame.viewport.width * 0.82,
            height: frame.viewport.height * 0.82,
            alignment: .bottom
        )
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let base = min(42, max(16, frame.viewport.height / 20))
        return min(max(12, frame.viewport.height * 0.12), TypographyResolver.scaled(base, settings: frame.typography))
    }
}
