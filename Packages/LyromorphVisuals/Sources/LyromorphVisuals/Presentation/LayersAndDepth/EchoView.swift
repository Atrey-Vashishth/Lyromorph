import SwiftUI

struct EchoView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
        let layerCount = frame.allowsAmbientMotion
            ? LayeredTextEngine.echoLayers(wordCount: visibleWords.count)
            : 0
        HStack(spacing: fontSize * 0.22) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                ZStack {
                    ForEach(0..<layerCount, id: \.self) { layer in
                        let depth = Double(layerCount - layer)
                        outlined(word.text)
                            .opacity(0.2 + Double(layer) * 0.08)
                            .offset(x: -depth * 2.2, y: depth * 1.8)
                    }
                    Text(word.text)
                        .foregroundStyle(.white)
                        .opacity(frame.allowsAmbientMotion ? 0.45 + word.revealProgress * 0.55 : 1)
                }
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .bold, choice: frame.typography.font))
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
            widthFactor: 1.45,
            maximum: 58,
            typography: frame.typography
        )
    }

    private func outlined(_ text: String) -> some View {
        let color = frame.palette.accent.swiftUIColor
        return Text(text)
            .foregroundStyle(.clear)
            .shadow(color: color, radius: 0, x: 0.8, y: 0)
            .shadow(color: color, radius: 0, x: -0.8, y: 0)
            .shadow(color: color, radius: 0, x: 0, y: 0.8)
            .shadow(color: color, radius: 0, x: 0, y: -0.8)
    }
}
