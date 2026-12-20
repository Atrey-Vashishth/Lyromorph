import SwiftUI

struct MosaicView: View {
    let frame: PresentationFrame

    var body: some View {
        let columnCount = WordLayoutEngine.mosaicColumns(
            viewportWidth: frame.viewport.width,
            wordCount: words.count
        )
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columnCount),
            spacing: 14
        ) {
            ForEach(words.indices, id: \.self) { index in
                let word = words[index]
                Text(word.text)
                    .opacity(frame.allowsAmbientMotion ? 0.4 + word.revealProgress * 0.6 : 1)
                    .rotationEffect(.degrees(frame.allowsAmbientMotion ? (index.isMultiple(of: 2) ? -5 : 5) : 0))
                    .offset(y: frame.allowsAmbientMotion ? shift(for: index) : 0)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .semibold, choice: frame.typography.font))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.3)
        .frame(
            maxWidth: frame.viewport.width * 0.88,
            maxHeight: frame.viewport.height * 0.82
        )
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var words: [PresentationWord] {
        frame.words
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.8,
            maximum: 40,
            typography: frame.typography
        )
    }

    private func shift(for index: Int) -> CGFloat {
        sin(frame.playbackPosition * 0.9 + Double(index) * 0.7) * 7
    }
}
