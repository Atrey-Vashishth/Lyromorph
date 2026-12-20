import SwiftUI

struct TypesetView: View {
    let frame: PresentationFrame

    var body: some View {
        PaperPage(seed: PaperPrintEngine.paperSeed(trackID: frame.trackID, lineIndex: frame.lineIndex)) {
            if frame.allowsAmbientMotion {
                ZStack {
                    ForEach(pageWords.indices, id: \.self) { index in
                        Text(pageWords[index].text)
                            .font(TypographyResolver.fittedFont(points: fontSize, weight: .black, choice: frame.typography.font))
                            .foregroundStyle(index == selectedPage ? frame.palette.highlight.swiftUIColor : Color(white: 0.13))
                            .opacity(index == selectedPage ? 1 : 0)
                            .rotation3DEffect(
                                .degrees(index == selectedPage ? -72 * (1 - pageProgress) : 0),
                                axis: (x: 0, y: 1, z: 0),
                                perspective: 0.45
                            )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(staticText)
                    .font(TypographyResolver.fittedFont(points: fontSize * 0.72, weight: .semibold, choice: frame.typography.font))
                    .foregroundStyle(Color(white: 0.13))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: frame.viewport.width * 0.76, height: frame.viewport.height * 0.64)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var pageWords: [PresentationWord] {
        Array(frame.words.suffix(4))
    }

    private var selectedPage: Int {
        guard !pageWords.isEmpty else { return 0 }
        return min(PaperPrintEngine.typesetPage(progress: lineProgress, pageCount: 4), pageWords.count - 1)
    }

    private var pageProgress: Double {
        let scaledProgress = lineProgress * 4
        return PresentationPrimitives.progress(position: scaledProgress - floor(scaledProgress), start: 0, end: 1)
    }

    private var lineProgress: Double {
        let line = frame.lyrics.lines[frame.lineIndex]
        return PresentationPrimitives.progress(
            position: frame.playbackPosition,
            start: line.start,
            end: line.end
        )
    }

    private var staticText: String {
        let text = WordLayoutEngine.reelWords(count: frame.words.count, maximum: 12)
            .map { frame.words[$0].text }
            .joined(separator: " ")
        return text.isEmpty ? " " : text
    }

    private var fontSize: CGFloat {
        let base = min(76, max(22, frame.viewport.height / 7))
        return min(max(16, frame.viewport.height * 0.28), TypographyResolver.scaled(base, settings: frame.typography))
    }
}
