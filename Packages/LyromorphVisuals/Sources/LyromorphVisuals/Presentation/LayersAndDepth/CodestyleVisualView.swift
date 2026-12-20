import SwiftUI
import LyromorphCore

struct CodestyleVisualView: View {
    let frame: PresentationFrame

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            fallbackRidgelines
            if SharedMetalContext.shared != nil {
                RidgelineMetalView(
                    audio: frame.audio,
                    allowsMotion: frame.allowsAmbientMotion,
                    time: frame.playbackPosition,
                    targetFPS: frame.targetFPS
                )
                .ignoresSafeArea()
            }
            VStack(spacing: 12) {
                if let activeWord = frame.words.last {
                    Text(activeWord.text)
                        .font(TypographyResolver.fittedFont(points: heroFontSize, weight: .bold, choice: frame.typography.font))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.25)
                }
                Text(frame.lineText)
                    .font(TypographyResolver.fittedFont(points: lineFontSize, weight: .medium, choice: frame.typography.font))
                    .foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: frame.viewport.width * 0.84)
            }
            .padding(24)
        }
        .frame(maxWidth: frame.viewport.width, maxHeight: frame.viewport.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private var fallbackRidgelines: some View {
        Canvas { graphics, size in
            let bands = SpectrumUniformPacker.pack(bands: frame.audio.spectrumBands)
            let ridges = RidgelineMetalView.ridgeCount
            let phase = frame.allowsAmbientMotion ? frame.playbackPosition * 0.8 : 0
            for ridge in 0..<ridges {
                let yBase: CGFloat = size.height * CGFloat(0.28 + Double(ridge) * 0.052)
                var path = Path()
                let steps = 32
                for step in 0...steps {
                    let u = Double(step) / Double(steps)
                    let x: CGFloat = CGFloat(u) * size.width
                    let bandIndex = min(31, Int(abs(u - 0.5) * 1.85 * 31.0))
                    let band = Double(bands[bandIndex])
                    let wave: CGFloat = CGFloat(sin(u * Double.pi * 3.0 + Double(ridge) * 0.7 + phase) * 8.0 + band * 22.0)
                    let pt = CGPoint(x: x, y: yBase - wave)
                    if step == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                }
                let opacity = 0.16 + Double(ridge) * 0.02
                graphics.stroke(path, with: .color(.white.opacity(opacity)), lineWidth: 1.2)
            }
        }
    }

    private var heroFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.words.last?.text.count ?? 1),
            widthFactor: 0.8,
            maximum: 72,
            verticalScale: 1.4,
            typography: frame.typography
        )
    }

    private var lineFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.lineText.count),
            widthFactor: 1.45,
            maximum: 26,
            verticalScale: 1.6,
            typography: frame.typography
        )
    }
}
