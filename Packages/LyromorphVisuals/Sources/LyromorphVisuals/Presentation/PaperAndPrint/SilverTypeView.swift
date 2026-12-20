import SwiftUI

struct SilverTypeView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 16)
        ZStack {
            Color(white: 0.055)
            PaperGrain(
                seed: PaperPrintEngine.paperSeed(trackID: frame.trackID, lineIndex: frame.lineIndex),
                color: .white
            )
            HStack(spacing: fontSize * 0.22) {
                ForEach(visibleWords, id: \.self) { index in
                    let word = frame.words[index]
                    let direction = index.isMultiple(of: 2) ? 1.0 : -1.0
                    Text(word.text)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(white: 0.48), .white, Color(white: 0.62), Color(white: 0.92)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: .black, radius: 0, x: 1.5, y: 2)
                        .offset(
                            x: frame.allowsAmbientMotion ? direction * (1 - word.revealProgress) * 28 : 0,
                            y: frame.allowsAmbientMotion ? direction * (1 - word.revealProgress) * 12 : 0
                        )
                        .scaleEffect(frame.allowsAmbientMotion ? 0.94 + word.revealProgress * 0.06 : 1)
                        .opacity(frame.allowsAmbientMotion ? 0.45 + word.revealProgress * 0.55 : 1)
                }
            }
            .font(TypographyResolver.fittedFont(points: fontSize, weight: .black, choice: frame.typography.font))
            .lineLimit(1)
            .minimumScaleFactor(0.2)
            .frame(maxWidth: frame.viewport.width * 0.88, maxHeight: frame.viewport.height * 0.82)
            .clipped()
        }
        .frame(width: frame.viewport.width, height: frame.viewport.height)
        .clipped()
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
            typography: frame.typography
        )
    }
}
