import SwiftUI

struct ClippingsView: View {
    let frame: PresentationFrame

    var body: some View {
        PaperPage(
            seed: PaperPrintEngine.paperSeed(trackID: frame.trackID, lineIndex: frame.lineIndex),
            paperColor: Color(white: 0.86),
            cornerRadius: 0,
            contentPadding: 28
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Text("LYRIC GAZETTE")
                    .font(.system(size: 13, weight: .bold, design: .serif))
                    .tracking(3)
                Rectangle()
                    .fill(Color(white: 0.15))
                    .frame(height: 2)
                HStack(spacing: 6) {
                    ForEach(0..<5, id: \.self) { _ in
                        Rectangle()
                            .fill(Color(white: 0.35).opacity(0.35))
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                    }
                }
                Text(activeText)
                    .font(TypographyResolver.fittedFont(points: fontSize, weight: .semibold, choice: frame.typography.font))
                    .foregroundStyle(Color(white: 0.08))
                    .background {
                        Rectangle()
                            .fill(frame.palette.accent.swiftUIColor.opacity(0.32))
                    }
                    .lineLimit(5)
                    .minimumScaleFactor(0.45)
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { _ in
                        VStack(spacing: 5) {
                            ForEach(0..<3, id: \.self) { _ in
                                Rectangle()
                                    .fill(Color(white: 0.28).opacity(0.28))
                                    .frame(height: 3)
                            }
                        }
                    }
                }
            }
        }
        .frame(width: frame.viewport.width * 0.82, height: frame.viewport.height * 0.74)
        .rotationEffect(.degrees(frame.allowsAmbientMotion ? (paperSeed - 0.5) * 2 : 0))
        .frame(width: frame.viewport.width, height: frame.viewport.height)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var activeText: String {
        let text = WordLayoutEngine.visibleWords(count: frame.words.count)
            .map { frame.words[$0].text }
            .joined(separator: " ")
        return text.isEmpty ? " " : text
    }

    private var paperSeed: Double {
        PaperPrintEngine.paperSeed(trackID: frame.trackID, lineIndex: frame.lineIndex)
    }

    private var fontSize: CGFloat {
        let base = min(48, max(20, frame.viewport.height / 10))
        return min(max(14, frame.viewport.height * 0.2), TypographyResolver.scaled(base, settings: frame.typography))
    }
}
