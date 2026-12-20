import SwiftUI

struct StoryboardView: View {
    let frame: PresentationFrame

    var body: some View {
        let indices = SceneEngine.scriptLineIndices(active: frame.lineIndex)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(indices, id: \.self) { index in
                let isOutgoing = index.isMultiple(of: 2)
                SceneMessageBubble(isOutgoing: isOutgoing, palette: frame.palette, typography: frame.typography) {
                    text(for: index)
                }
                .frame(maxWidth: .infinity, alignment: isOutgoing ? .trailing : .leading)
                .offset(x: frame.allowsAmbientMotion ? offset(for: index) : 0)
            }
        }
        .padding(24)
        .frame(
            width: frame.viewport.width * 0.86,
            height: frame.viewport.height * 0.82,
            alignment: .bottom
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

    private func offset(for index: Int) -> Double {
        sin(frame.playbackPosition * 1.4 + Double(index)) * 12
    }
}
