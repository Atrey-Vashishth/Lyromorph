import SwiftUI
import LyromorphCore

struct ConstellationView: View {
    let frame: PresentationFrame

    var body: some View {
        let visibleWords = WordLayoutEngine.visibleWords(count: frame.words.count)
        ZStack {
            Canvas { graphics, size in
                drawSky(graphics: graphics, size: size)
            }
            .frame(width: frame.viewport.width, height: frame.viewport.height)
            .accessibilityHidden(true)

            HStack(spacing: fontSize * 0.24) {
                ForEach(visibleWords, id: \.self) { index in
                    let word = frame.words[index]
                    let orbit = CameraLensEngine.lyricOrbitOffset(
                        position: frame.playbackPosition,
                        seed: "\(frame.trackID):\(frame.lineIndex):\(word.originalIndex):lyric",
                        allowsMotion: frame.allowsAmbientMotion,
                        viewport: frame.viewport
                    )
                    Text(word.text)
                        .foregroundStyle(index == visibleWords.last ? frame.palette.highlight.swiftUIColor : .white)
                        .opacity(frame.allowsAmbientMotion ? 0.5 + word.revealProgress * 0.5 : 1)
                        .offset(x: orbit.x, y: orbit.y)
                }
            }
            .font(TypographyResolver.fittedFont(points: fontSize, weight: .medium, choice: frame.typography.font))
            .lineLimit(1)
            .minimumScaleFactor(0.2)
            .frame(maxWidth: frame.viewport.width * 0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fontSize: CGFloat {
        let characterCount = max(1, frame.lineText.count)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: characterCount,
            widthFactor: 1.5,
            maximum: 58,
            typography: frame.typography
        )
    }

    private func drawSky(graphics: GraphicsContext, size: CGSize) {
        let viewport = ViewportSize(width: size.width, height: size.height)
        let minimumDimension = min(size.width, size.height)
        let count = CameraLensEngine.starCount(viewport: viewport)
        guard count > 0, minimumDimension > 0 else { return }

        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        for ring in 0..<3 {
            let radius = minimumDimension * (0.16 + Double(ring) * 0.1)
            let rect = CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            graphics.stroke(
                Path(ellipseIn: rect),
                with: .color(frame.palette.primary.swiftUIColor.opacity(0.08)),
                lineWidth: 0.7
            )
        }

        let time = frame.allowsAmbientMotion && frame.playbackPosition.isFinite ? frame.playbackPosition : 0
        for index in 0..<count {
            let angleSeed = PresentationPrimitives.stableUnit(seed: "\(frame.trackID):\(index):angle")
            let radiusSeed = PresentationPrimitives.stableUnit(seed: "\(frame.trackID):\(index):radius")
            let sizeSeed = PresentationPrimitives.stableUnit(seed: "\(frame.trackID):\(index):size")
            let angle = angleSeed * 2 * .pi + time * (0.025 + Double(index % 3) * 0.01)
            let point = CameraLensEngine.orbitPoint(
                angle: angle,
                radius: minimumDimension * (0.12 + radiusSeed * 0.26),
                viewport: viewport
            )
            let radius = 0.7 + sizeSeed * 1.4
            let rect = CGRect(
                x: point.x - radius,
                y: point.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            let color = index.isMultiple(of: 3)
                ? frame.palette.accent.swiftUIColor
                : frame.palette.primary.swiftUIColor
            graphics.fill(
                Path(ellipseIn: rect),
                with: .color(color.opacity(0.2 + sizeSeed * 0.45))
            )
        }
    }
}
