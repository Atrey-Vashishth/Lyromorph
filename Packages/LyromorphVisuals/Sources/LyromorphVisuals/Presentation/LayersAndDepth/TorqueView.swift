import SwiftUI

struct TorqueView: View {
    let frame: PresentationFrame

    var body: some View {
        let sceneIndex = LayeredTextEngine.torqueSceneIndex(progress: lineProgress)
        ZStack {
            wordFlow(scene: 0)
                .opacity(sceneIndex == 0 ? 1 : 0)
                .offset(
                    x: frame.allowsAmbientMotion ? (sceneIndex == 0 ? -10 : -40) : 0,
                    y: frame.allowsAmbientMotion ? -10 : 0
                )
                .rotationEffect(.degrees(frame.allowsAmbientMotion ? -5 : 0))
            wordFlow(scene: 1)
                .opacity(sceneIndex == 1 ? 1 : 0)
                .offset(
                    x: frame.allowsAmbientMotion ? (sceneIndex == 1 ? 10 : 40) : 0,
                    y: frame.allowsAmbientMotion ? 10 : 0
                )
                .rotationEffect(.degrees(frame.allowsAmbientMotion ? 5 : 0))
        }
        .font(TypographyResolver.fittedFont(points: fontSize, weight: .heavy, choice: frame.typography.font))
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.84, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var lineProgress: Double {
        let line = frame.lyrics.lines[frame.lineIndex]
        return PresentationPrimitives.progress(
            position: frame.playbackPosition,
            start: line.start,
            end: line.end
        )
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.5,
            maximum: 62,
            typography: frame.typography
        )
    }

    private func wordFlow(scene: Int) -> some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        let shadowColor = scene == 0 ? frame.palette.secondary.swiftUIColor : frame.palette.accent.swiftUIColor
        return HStack(spacing: fontSize * 0.2) {
            ForEach(visibleWords, id: \.self) { index in
                Text(frame.words[index].text)
                    .opacity(frame.allowsAmbientMotion ? 0.5 + frame.words[index].revealProgress * 0.5 : 1)
            }
        }
        .foregroundStyle(scene == 0 || !frame.allowsAmbientMotion ? .white : frame.palette.accent.swiftUIColor)
        .shadow(
            color: frame.allowsAmbientMotion ? shadowColor : .clear,
            radius: 0,
            x: frame.allowsAmbientMotion ? (scene == 0 ? 2 : -2) : 0,
            y: frame.allowsAmbientMotion ? 2 : 0
        )
    }
}
