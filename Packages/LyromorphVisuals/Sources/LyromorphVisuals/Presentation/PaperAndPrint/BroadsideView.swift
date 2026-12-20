import SwiftUI

struct BroadsideView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
        HStack(spacing: fontSize * 0.22) {
            ForEach(visibleWords, id: \.self) { index in
                let word = frame.words[index]
                let direction = index.isMultiple(of: 2) ? 1.0 : -1.0
                PaperPage(
                    seed: ticketSeed(index: index),
                    paperColor: index.isMultiple(of: 2)
                        ? Color(red: 0.91, green: 0.86, blue: 0.72)
                        : Color(red: 0.86, green: 0.88, blue: 0.82),
                    cornerRadius: 2,
                    contentPadding: fontSize * 0.24
                ) {
                    Text(word.text)
                        .foregroundStyle(Color(white: 0.12))
                }
                .rotationEffect(.degrees(frame.allowsAmbientMotion ? direction * 4 : 0))
                .offset(
                    x: frame.allowsAmbientMotion ? direction * (1 - word.revealProgress) * 26 : 0,
                    y: frame.allowsAmbientMotion ? direction * 8 : 0
                )
                .opacity(frame.allowsAmbientMotion ? 0.55 + word.revealProgress * 0.45 : 1)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .heavy, choice: frame.typography.font))
        .lineLimit(1)
        .minimumScaleFactor(0.25)
        .frame(maxWidth: frame.viewport.width * 0.9, maxHeight: frame.viewport.height * 0.82)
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
            maximum: 46,
            verticalScale: 1.5,
            typography: frame.typography
        )
    }

    private func ticketSeed(index: Int) -> Double {
        PaperPrintEngine.paperSeed(trackID: frame.trackID, lineIndex: frame.lineIndex)
            + Double(index) * 0.000_119
    }
}
