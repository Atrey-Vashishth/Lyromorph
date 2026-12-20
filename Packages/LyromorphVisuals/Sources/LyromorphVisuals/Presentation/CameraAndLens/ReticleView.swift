import AppKit
import SwiftUI
import LyromorphCore

struct ReticleView: View {
    let frame: PresentationFrame

    var body: some View {
        let activeWord = frame.words.last
        let diameter = min(frame.viewport.width, frame.viewport.height) * 0.62
        let artSize = max(48, min(140, diameter * 0.28))
        let reticleRotation = frame.allowsAmbientMotion
            ? CameraLensEngine.lensPhase(position: frame.playbackPosition, allowsMotion: true) * 18
            : 0
        let pulseScale = frame.allowsAmbientMotion
            ? 1.0 + CGFloat(min(1, max(0, frame.audio.onsetPulse))) * 0.06
            : 1.0

        ZStack {
            // Sequential luminous vectors connecting revealed words around the reticle ring
            luminousVectors(diameter: diameter)
                .accessibilityHidden(true)

            Circle()
                .stroke(frame.palette.accent.swiftUIColor.opacity(0.32), lineWidth: 1.5)
                .frame(width: diameter, height: diameter)
                .scaleEffect(pulseScale)
            Circle()
                .stroke(.white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 10]))
                .frame(width: diameter * 0.78, height: diameter * 0.78)
                .rotationEffect(.degrees(-reticleRotation))

            crosshairTicks(diameter: diameter)
                .rotationEffect(.degrees(reticleRotation))
                .accessibilityHidden(true)

            VStack(spacing: 12) {
                artworkBadge(size: artSize)
                    .accessibilityHidden(true)
                if let activeWord {
                    Text(activeWord.text)
                        .font(TypographyResolver.fittedFont(points: activeFontSize, weight: .bold, choice: frame.typography.font))
                        .foregroundStyle(frame.palette.highlight.swiftUIColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.3)
                        .scaleEffect(frame.allowsAmbientMotion ? 0.94 + activeWord.revealProgress * 0.08 : 1)
                }
                Text(frame.lineText)
                    .font(TypographyResolver.fittedFont(points: contextFontSize, weight: .medium, choice: frame.typography.font))
                    .foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: max(120, diameter * 0.85))
            }
            .padding(16)
        }
        .frame(maxWidth: frame.viewport.width * 0.92, maxHeight: frame.viewport.height * 0.86)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    @ViewBuilder
    private func artworkBadge(size: CGFloat) -> some View {
        if let data = frame.artworkData, let image = NSImage(data: data) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                        .stroke(.white.opacity(0.24), lineWidth: 1)
                )
        } else {
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            frame.palette.primary.swiftUIColor.opacity(0.38),
                            frame.palette.accent.swiftUIColor.opacity(0.22)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .overlay(
                    Image(systemName: "scope")
                        .font(.system(size: size * 0.36, weight: .light))
                        .foregroundStyle(.white.opacity(0.62))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                        .stroke(.white.opacity(0.18), lineWidth: 1)
                )
        }
    }

    private func luminousVectors(diameter: CGFloat) -> some View {
        let count = frame.words.count
        let radius = diameter * 0.44
        return Canvas { graphics, size in
            guard count >= 2 else { return }
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let points: [CGPoint] = (0..<count).map { index -> CGPoint in
                let fraction = Double(index) / Double(max(1, count))
                let angle = -Double.pi / 2.0 + fraction * 2.0 * Double.pi
                let x: CGFloat = center.x + CGFloat(cos(angle)) * radius
                let y: CGFloat = center.y + CGFloat(sin(angle)) * radius
                return CGPoint(x: x, y: y)
            }
            var path = Path()
            path.move(to: points[0])
            for pt in points.dropFirst() {
                path.addLine(to: pt)
            }
            graphics.stroke(
                path,
                with: .color(frame.palette.highlight.swiftUIColor.opacity(0.45)),
                lineWidth: 1.4
            )
            for (index, pt) in points.enumerated() {
                let isActive = index == count - 1
                let r: CGFloat = isActive ? 4.2 : 2.2
                graphics.fill(
                    Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                    with: .color(isActive ? frame.palette.highlight.swiftUIColor : frame.palette.accent.swiftUIColor.opacity(0.75))
                )
            }
        }
        .frame(width: diameter * 1.1, height: diameter * 1.1)
    }

    private func crosshairTicks(diameter: CGFloat) -> some View {
        let half = diameter * 0.56
        let inner = diameter * 0.44
        return ZStack {
            ForEach(0..<4, id: \.self) { quadrant in
                Rectangle()
                    .fill(frame.palette.primary.swiftUIColor.opacity(0.7))
                    .frame(width: max(2, (half - inner) * 0.7), height: 2)
                    .offset(x: (half + inner) * 0.5)
                    .rotationEffect(.degrees(Double(quadrant) * 90))
            }
            cornerBrackets(size: diameter * 0.88)
        }
    }

    private func cornerBrackets(size: CGFloat) -> some View {
        let arm = max(14, size * 0.08)
        let offset = size * 0.36
        return ZStack {
            ForEach(0..<4, id: \.self) { index in
                Path { path in
                    path.move(to: CGPoint(x: -arm, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: -arm))
                }
                .stroke(.white.opacity(0.5), lineWidth: 1.5)
                .frame(width: arm, height: arm)
                .offset(x: offset, y: offset)
                .rotationEffect(.degrees(Double(index) * 90))
            }
        }
    }

    private var activeFontSize: CGFloat {
        let wordLength = max(1, frame.words.last?.text.count ?? 1)
        return PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: wordLength,
            widthFactor: 0.78,
            maximum: 76,
            verticalScale: 1.35,
            typography: frame.typography
        )
    }

    private var contextFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.lineText.count),
            widthFactor: 1.2,
            maximum: 22,
            verticalScale: 1.5,
            typography: frame.typography
        )
    }
}
