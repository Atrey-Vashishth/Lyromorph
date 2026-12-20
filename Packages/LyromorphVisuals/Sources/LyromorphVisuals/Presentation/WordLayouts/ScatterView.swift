import SwiftUI

struct ScatterView: View {
    let frame: PresentationFrame

    var body: some View {
        Group {
            if frame.allowsAmbientMotion {
                let offsets = WordLayoutEngine.scatterOffsets(indices: words.map(\.originalIndex), seed: seed)
                ZStack {
                    ForEach(words.indices, id: \.self) { index in
                        let word = words[index]
                        Text(word.text)
                            .opacity(0.25 + word.revealProgress * 0.75)
                            .offset(
                                x: offsets[index].x,
                                y: offsets[index].y + (1 - word.revealProgress) * 18
                            )
                            .rotationEffect(.degrees(rotation(for: word.originalIndex)))
                    }
                }
                .frame(
                    width: min(frame.viewport.width * 0.88, 760),
                    height: min(frame.viewport.height * 0.72, 420)
                )
            } else {
                HStack(spacing: fontSize * 0.22) {
                    ForEach(words.indices, id: \.self) { index in
                        Text(words[index].text)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.25)
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .heavy, choice: frame.typography.font))
        .foregroundStyle(.white)
        .frame(maxWidth: frame.viewport.width * 0.9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var words: [PresentationWord] {
        frame.words
    }

    private var seed: String {
        "\(frame.trackID):\(frame.lineIndex)"
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.8,
            maximum: 48,
            typography: frame.typography
        )
    }

    private func rotation(for index: Int) -> Double {
        (PresentationPrimitives.stableUnit(seed: "\(seed):\(index):rotation") - 0.5) * 24
    }
}
