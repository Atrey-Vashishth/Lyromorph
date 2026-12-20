import SwiftUI

struct PrismView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 16)
        let layerCount = frame.allowsAmbientMotion
            ? LayeredTextEngine.prismLayers(wordCount: visibleWords.count)
            : 0
        HStack(spacing: fontSize * 0.2) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                ZStack {
                    ForEach(0..<layerCount, id: \.self) { layer in
                        let depth = Double(layerCount - layer)
                        Text(word.text)
                            .foregroundStyle(layerColor(layer).opacity(0.7))
                            .offset(x: depth * 1.6, y: depth * 1.4)
                    }
                    Text(word.text)
                        .foregroundStyle(.white)
                        .opacity(frame.allowsAmbientMotion ? 0.5 + word.revealProgress * 0.5 : 1)
                }
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .heavy, choice: frame.typography.font))
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.84, maxHeight: frame.viewport.height * 0.82)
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
            maximum: 62,
            typography: frame.typography
        )
    }

    private func layerColor(_ layer: Int) -> Color {
        switch layer % 3 {
        case 0:
            frame.palette.accent.swiftUIColor
        case 1:
            frame.palette.secondary.swiftUIColor
        default:
            frame.palette.primary.swiftUIColor
        }
    }
}
