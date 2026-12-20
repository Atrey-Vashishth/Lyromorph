import SwiftUI

struct ScriptView: View {
    let frame: PresentationFrame

    var body: some View {
        let indices = SceneEngine.scriptLineIndices(active: frame.lineIndex)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(index + 1)")
                        .foregroundStyle(.white.opacity(0.35))
                        .frame(width: 32, alignment: .trailing)
                    Image(systemName: index == frame.lineIndex ? "terminal.fill" : "chevron.right")
                        .foregroundStyle(frame.palette.accent.swiftUIColor)
                        .frame(width: 18)
                    text(for: index)
                        .foregroundStyle(index == frame.lineIndex ? .white : .white.opacity(0.5))
                }
            }
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .medium, choice: frame.typography.font))
        .monospacedDigit()
        .lineLimit(2)
        .minimumScaleFactor(0.5)
        .padding(24)
        .frame(
            width: frame.viewport.width * 0.86,
            height: frame.viewport.height * 0.82,
            alignment: .bottomLeading
        )
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    @ViewBuilder private func text(for index: Int) -> some View {
        if index == frame.lineIndex {
            SceneTypewriterText(
                text: frame.lineText,
                progress: lineProgress,
                allowsMotion: frame.allowsAmbientMotion
            )
        } else {
            Text(frame.lyrics.lines[index].text)
        }
    }

    private var lineProgress: Double {
        let line = frame.lyrics.lines[frame.lineIndex]
        return SceneEngine.portalProgress(
            position: frame.playbackPosition,
            start: line.start,
            end: line.end
        )
    }

    private var fontSize: CGFloat {
        let base = min(28, max(15, frame.viewport.height / 28))
        return min(max(12, frame.viewport.height * 0.12), TypographyResolver.scaled(base, settings: frame.typography))
    }
}
