import SwiftUI

struct StompView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
        let content = StretchImpactEngine.stompContent(visibleWords.map { frame.words[$0].text })
        Group {
            if frame.allowsAmbientMotion {
                HStack(spacing: 0) {
                    ForEach(Array(content.history.enumerated()), id: \.offset) { index, character in
                        let angle = StretchImpactEngine.stompAngle(progress: activeProgress)
                        Text(String(character))
                            .rotationEffect(.degrees(angle * (index.isMultiple(of: 2) ? 1 : -0.5)))
                            .scaleEffect(1 + abs(angle) / 24 * 0.15)
                            .offset(y: abs(angle) * 0.25)
                    }
                    Text(content.activeWord)
                        .rotationEffect(.degrees(StretchImpactEngine.stompAngle(progress: activeProgress) * -0.5))
                        .scaleEffect(1 + abs(StretchImpactEngine.stompAngle(progress: activeProgress)) / 24 * 0.15)
                        .offset(y: abs(StretchImpactEngine.stompAngle(progress: activeProgress)) * 0.25)
                        .padding(.leading, content.history.isEmpty ? 0 : 4)
                }
            } else {
                Text(content.history + (content.history.isEmpty ? "" : " ") + content.activeWord)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .black, choice: frame.typography.font))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.88)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var activeProgress: Double {
        frame.words.last?.revealProgress ?? 1
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.7,
            maximum: 68,
            verticalScale: 1.15,
            typography: frame.typography
        )
    }
}
