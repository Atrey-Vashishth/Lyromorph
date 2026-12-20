import SwiftUI

struct HighlighterView: View {
    let frame: PresentationFrame

    var body: some View {
        PaperPage(
            seed: PaperPrintEngine.paperSeed(trackID: frame.trackID, lineIndex: frame.lineIndex),
            paperColor: Color(red: 0.94, green: 0.92, blue: 0.84),
            cornerRadius: 2,
            contentPadding: 34
        ) {
            VStack(alignment: .leading, spacing: 20) {
                Text("CHAPTER \(frame.lineIndex + 1)")
                    .font(.system(size: 12, weight: .medium, design: .serif))
                    .tracking(2)
                    .foregroundStyle(Color(white: 0.32))
                Rectangle()
                    .fill(Color(white: 0.3).opacity(0.35))
                    .frame(height: 1)
                HStack(spacing: fontSize * 0.24) {
                    ForEach(visibleWords, id: \.self) { index in
                        highlightedWord(frame.words[index])
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.25)
                Spacer(minLength: 0)
                VStack(spacing: 9) {
                    ForEach(0..<4, id: \.self) { _ in
                        Rectangle()
                            .fill(Color(white: 0.35).opacity(0.2))
                            .frame(height: 2)
                    }
                }
            }
        }
        .frame(width: frame.viewport.width * 0.8, height: frame.viewport.height * 0.68)
        .frame(maxWidth: frame.viewport.width, maxHeight: frame.viewport.height)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var visibleWords: [Int] {
        WordLayoutEngine.reelWords(count: frame.words.count, maximum: 16)
    }

    private var fontSize: CGFloat {
        let base = min(46, max(18, frame.viewport.height / 11))
        return min(max(14, frame.viewport.height * 0.18), TypographyResolver.scaled(base, settings: frame.typography))
    }

    private func highlightedWord(_ word: PresentationWord) -> some View {
        Text(word.text)
            .font(TypographyResolver.fittedFont(points: fontSize, weight: .medium, choice: frame.typography.font))
            .foregroundStyle(Color(white: 0.12))
            .background(alignment: .leading) {
                GeometryReader { geometry in
                    Rectangle()
                        .fill(frame.palette.accent.swiftUIColor.opacity(0.44))
                        .frame(
                            width: PaperPrintEngine.highlightWidth(
                                progress: frame.allowsAmbientMotion ? word.revealProgress : 1,
                                textWidth: geometry.size.width
                            ),
                            height: geometry.size.height * 0.82
                        )
                        .offset(y: geometry.size.height * 0.12)
                }
                .clipped()
            }
    }
}
