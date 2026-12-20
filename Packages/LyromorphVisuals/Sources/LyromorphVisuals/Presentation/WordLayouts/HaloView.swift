import SwiftUI
import LyromorphCore

struct HaloView: View {
    nonisolated static let maximumWords = 16

    nonisolated static func visibleIndices(wordCount: Int) -> [Int] {
        WordLayoutEngine.reelWords(count: wordCount, maximum: maximumWords)
    }

    nonisolated static func angles(count: Int, rotation: Double) -> [Double] {
        guard count > 0 else { return [] }
        let denominator = Double(count)
        let baseAngle = -Double.pi / 2.0 + rotation
        let fullTurn = 2.0 * Double.pi
        return (0..<count).map { index -> Double in
            let fraction = Double(index) / denominator
            return baseAngle + fraction * fullTurn
        }
    }

    let frame: PresentationFrame

    var body: some View {
        let indices = Self.visibleIndices(wordCount: frame.words.count)
        let activeWord = frame.words.last

        Group {
            if frame.allowsAmbientMotion {
                radialHalo(indices: indices, activeWord: activeWord)
            } else {
                // Reduced-motion horizontal fallback
                VStack(spacing: 16) {
                    if let activeWord {
                        Text(activeWord.text)
                            .font(TypographyResolver.fittedFont(points: crownFontSize, weight: .bold, choice: frame.typography.font))
                            .foregroundStyle(frame.palette.highlight.swiftUIColor)
                    }
                    Text(frame.lineText)
                        .font(TypographyResolver.fittedFont(points: ringFontSize, weight: .medium, choice: frame.typography.font))
                        .foregroundStyle(.white.opacity(0.84))
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
        }
        .frame(maxWidth: frame.viewport.width * 0.92, maxHeight: frame.viewport.height * 0.88)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private func radialHalo(indices: [Int], activeWord: PresentationWord?) -> some View {
        let diameter = min(frame.viewport.width, frame.viewport.height) * 0.68
        let radius = diameter * 0.44
        let rotation = CameraLensEngine.lensPhase(position: frame.playbackPosition, allowsMotion: true) * 0.6
        let ringAngles = Self.angles(count: indices.count, rotation: rotation)

        return ZStack {
            Circle()
                .stroke(frame.palette.accent.swiftUIColor.opacity(0.26), lineWidth: 1.5)
                .frame(width: radius * 2, height: radius * 2)

            ForEach(Array(indices.enumerated()), id: \.offset) { offset, wordIndex in
                let word = frame.words[wordIndex]
                let angle = ringAngles[offset]
                let isActive = offset == indices.count - 1
                Text(word.text)
                    .font(TypographyResolver.fittedFont(points: ringFontSize, weight: isActive ? .bold : .medium, choice: frame.typography.font))
                    .foregroundStyle(isActive ? frame.palette.highlight.swiftUIColor : .white.opacity(0.68))
                    .offset(x: cos(angle) * radius, y: sin(angle) * radius)
            }

            if let activeWord {
                Text(activeWord.text)
                    .font(TypographyResolver.fittedFont(points: crownFontSize, weight: .bold, choice: frame.typography.font))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(frame.palette.primary.swiftUIColor.opacity(0.28), in: Capsule())
                    .offset(y: -radius * 0.02)
            }
        }
        .frame(width: diameter, height: diameter)
    }

    private var ringFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.words.map(\.text.count).max() ?? 1),
            widthFactor: 0.45,
            maximum: 22,
            verticalScale: 2.4,
            typography: frame.typography
        )
    }

    private var crownFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.words.last?.text.count ?? 1),
            widthFactor: 0.72,
            maximum: 54,
            verticalScale: 1.5,
            typography: frame.typography
        )
    }
}
