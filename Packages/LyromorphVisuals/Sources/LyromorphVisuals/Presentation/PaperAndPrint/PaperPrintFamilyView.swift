import SwiftUI
import LyromorphCore

struct PaperPrintFamilyView: View {
    let route: PresentationRoute
    let frame: PresentationFrame

    var body: some View {
        switch route {
        case .styleBroadside:
            BroadsideView(frame: frame)
        case .styleTypeset:
            TypesetView(frame: frame)
        case .styleClippings:
            ClippingsView(frame: frame)
        case .styleSilverType:
            SilverTypeView(frame: frame)
        case .styleHighlighter:
            HighlighterView(frame: frame)
        default:
            VisualEmptyState(quality: frame.quality, palette: frame.palette, hasTrack: true)
        }
    }
}

struct PaperPage<Content: View>: View {
    let seed: Double
    let paperColor: Color
    let cornerRadius: CGFloat
    let contentPadding: CGFloat
    private let content: Content

    init(
        seed: Double,
        paperColor: Color = Color(red: 0.91, green: 0.88, blue: 0.79),
        cornerRadius: CGFloat = 3,
        contentPadding: CGFloat = 24,
        @ViewBuilder content: () -> Content
    ) {
        self.seed = seed
        self.paperColor = paperColor
        self.cornerRadius = cornerRadius
        self.contentPadding = contentPadding
        self.content = content()
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(paperColor)
            PaperGrain(seed: seed, color: .black)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            content
                .padding(contentPadding)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(.black.opacity(0.16), lineWidth: 0.8)
        }
        .shadow(color: .black.opacity(0.24), radius: 8, y: 5)
    }
}

struct PaperGrain: View {
    let seed: Double
    let color: Color

    var body: some View {
        Canvas { graphics, size in
            guard size.width > 0, size.height > 0 else { return }
            for index in 0..<36 {
                let x = PresentationPrimitives.stableUnit(seed: "\(seed):\(index):x")
                let y = PresentationPrimitives.stableUnit(seed: "\(seed):\(index):y")
                let length = 1 + PresentationPrimitives.stableUnit(seed: "\(seed):\(index):length") * 4
                let opacity = 0.025 + PresentationPrimitives.stableUnit(seed: "\(seed):\(index):opacity") * 0.055
                let rect = CGRect(x: x * size.width, y: y * size.height, width: length, height: 0.65)
                graphics.fill(Path(ellipseIn: rect), with: .color(color.opacity(opacity)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
