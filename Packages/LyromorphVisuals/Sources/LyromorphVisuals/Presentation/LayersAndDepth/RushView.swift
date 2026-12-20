import SwiftUI

struct RushView: View {
    let frame: PresentationFrame

    var body: some View {
        let indices = LayeredTextEngine.rushHistory(active: frame.lineIndex)
        VStack(spacing: 12) {
            ForEach(indices, id: \.self) { index in
                let isActive = index == frame.lineIndex
                let distance = frame.lineIndex - index
                Text(isActive ? activeText : frame.lyrics.lines[index].text)
                    .font(TypographyResolver.fittedFont(
                        points: isActive ? fontSize : fontSize * 0.55,
                        weight: isActive ? .heavy : .medium,
                        choice: frame.typography.font
                    ))
                    .foregroundStyle(isActive ? frame.palette.highlight.swiftUIColor : .white.opacity(0.38))
                    .scaleEffect(frame.allowsAmbientMotion ? scale(isActive: isActive, distance: distance) : 1)
                    .rotation3DEffect(
                        .degrees(frame.allowsAmbientMotion ? Double(distance) * -16 : 0),
                        axis: (x: 1, y: 0, z: 0),
                        perspective: 0.5
                    )
                    .offset(y: frame.allowsAmbientMotion && isActive ? (1 - lineProgress) * 24 : 0)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.2)
        .frame(maxWidth: frame.viewport.width * 0.88, maxHeight: frame.viewport.height * 0.82)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var activeText: String {
        WordLayoutEngine.visibleWords(count: frame.words.count)
            .map { frame.words[$0].text }
            .joined(separator: " ")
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
        let base = min(58, max(18, frame.viewport.height / 8))
        return min(frame.viewport.height * 0.22, TypographyResolver.scaled(base, settings: frame.typography))
    }

    private func scale(isActive: Bool, distance: Int) -> Double {
        if isActive {
            return 1 + (1 - lineProgress) * 0.16
        }
        return max(0.6, 1 - Double(distance) * 0.12)
    }
}
