import AppKit
import SwiftUI
import LyromorphCore

struct AmbientLockScreenView: View {
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter
    }()

    let frame: PresentationFrame

    var body: some View {
        let driftY = frame.allowsAmbientMotion
            ? sin(frame.playbackPosition * 0.4) * 6
            : 0
        let breathScale = frame.allowsAmbientMotion
            ? 1.0 + sin(frame.playbackPosition * 0.35) * 0.015
            : 1.0

        ZStack {
            if let data = frame.artworkData, let image = NSImage(data: data) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .overlay(Color.black.opacity(0.56))
                    .ignoresSafeArea()
            }

            VStack(spacing: 22) {
                if frame.allowsAmbientMotion {
                    TimelineView(.periodic(from: .now, by: 15)) { context in
                        clockContent(date: context.date, breathScale: breathScale)
                    }
                } else {
                    clockContent(date: Date(), breathScale: 1.0)
                }

                VStack(spacing: 8) {
                    Text(frame.lineText)
                        .font(TypographyResolver.fittedFont(points: lyricFontSize, weight: .semibold, choice: frame.typography.font))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .frame(maxWidth: min(760, frame.viewport.width * 0.84))
                    if let activeWord = frame.words.last {
                        Capsule()
                            .fill(frame.palette.accent.swiftUIColor.opacity(0.55))
                            .frame(width: max(28, CGFloat(activeWord.revealProgress) * 96), height: 3)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(.white.opacity(0.14), lineWidth: 1)
                )
                .offset(y: driftY)
            }
            .padding(24)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(frame.lineText)
    }

    private func clockContent(date: Date, breathScale: CGFloat) -> some View {
        VStack(spacing: 4) {
            Text(Self.dateFormatter.string(from: date))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white.opacity(0.75))
            Text(Self.timeFormatter.string(from: date))
                .font(.system(size: timeFontSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.92))
        }
        .scaleEffect(breathScale)
    }

    private var timeFontSize: CGFloat {
        max(44, min(92, min(frame.viewport.width, frame.viewport.height) * 0.16))
    }

    private var lyricFontSize: CGFloat {
        PresentationPrimitives.fontSize(
            viewport: frame.viewport,
            characterCount: max(1, frame.lineText.count),
            widthFactor: 1.5,
            maximum: 34,
            verticalScale: 1.6,
            typography: frame.typography
        )
    }
}
