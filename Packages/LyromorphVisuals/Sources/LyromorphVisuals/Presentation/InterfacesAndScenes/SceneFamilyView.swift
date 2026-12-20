import SwiftUI
import LyromorphCore

struct SceneFamilyView: View {
    let route: PresentationRoute
    let frame: PresentationFrame

    var body: some View {
        switch route {
        case .stylePortal:
            PortalView(frame: frame)
        case .styleStoryboard:
            StoryboardView(frame: frame)
        case .styleScript:
            ScriptView(frame: frame)
        case .styleCutscene:
            CutsceneView(frame: frame)
        default:
            VisualEmptyState(quality: frame.quality, palette: frame.palette, hasTrack: true)
        }
    }
}

struct SceneTypewriterText: View {
    let text: String
    let progress: Double
    let allowsMotion: Bool

    var body: some View {
        Text(SceneEngine.textPrefix(text, characterCount: characterCount))
    }

    private var characterCount: Int {
        guard allowsMotion else { return text.count }
        let progress = SceneEngine.portalProgress(position: progress, start: 0, end: 1)
        return Int(Double(text.count) * progress)
    }
}

struct SceneLyricView: View {
    let frame: PresentationFrame

    var body: some View {
        let size = min(
            max(16, frame.viewport.height * 0.2),
            TypographyResolver.scaled(min(52, max(20, frame.viewport.height / 12)), settings: frame.typography)
        )
        Text(frame.lineText)
            .font(TypographyResolver.fittedFont(points: size, weight: .bold, choice: frame.typography.font))
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.4)
            .padding(28)
    }
}

struct SceneMessageBubble<Content: View>: View {
    let isOutgoing: Bool
    let palette: ColorPalette
    let typography: TypographySettings
    private let content: Content

    init(
        isOutgoing: Bool,
        palette: ColorPalette,
        typography: TypographySettings = TypographySettings(),
        @ViewBuilder content: () -> Content
    ) {
        self.isOutgoing = isOutgoing
        self.palette = palette
        self.typography = typography
        self.content = content()
    }

    var body: some View {
        content
            .font(TypographyResolver.font(points: 19, weight: .medium, settings: typography))
            .foregroundStyle(.white)
            .lineLimit(3)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                isOutgoing ? palette.primary.swiftUIColor : Color(red: 0.149, green: 0.149, blue: 0.161),
                in: RoundedRectangle(cornerRadius: 19, style: .continuous)
            )
            .frame(maxWidth: 520, alignment: isOutgoing ? .trailing : .leading)
    }
}
