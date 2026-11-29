import SwiftUI
import LyromorphCore
import LyromorphVisuals

struct VisualizerWindowView: View {
    let model: AppModel
    let forcedTheme: VisualizerThemeKind?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            if ScreensaverPolicy.shouldPresentClockOnly(isScreensaver: model.lifecycle == .screensaverActive, isPlaying: model.isPlaying) {
                ZStack {
                    Color.black.ignoresSafeArea()
                    LockScreenClockOverlay(palette: model.frameState(for: geometry.size).palette)
                    MetalEdgeGlowView(state: model.frameState(for: geometry.size), isActive: model.isVisible)
                }
            } else {
            VisualizerStageView(
                state: model.frameState(for: geometry.size),
                theme: forcedTheme ?? model.settings.selectedTheme,
                backdropMode: Binding(
                    get: { model.settings.backdropMode },
                    set: { model.settings.backdropMode = $0 }
                ),
                transport: model.transportActions(),
                isActive: model.isVisible,
                motionPaused: model.settings.ambientMotionPaused,
                onThemeSelected: { theme in Task { @MainActor in model.settings.selectedTheme = theme } },
                onToggleClock: { Task { @MainActor in model.settings.showsClock.toggle() } },
                onGlowSettings: { Task { @MainActor in model.showingGlowSettings = true } },
                onToggleMotion: { Task { @MainActor in model.settings.ambientMotionPaused.toggle() } }
            )
            }
        }
        .background(.black)
        .onAppear { model.systemReduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, newValue in model.systemReduceMotion = newValue }
        .popover(isPresented: Binding(
            get: { model.showingGlowSettings },
            set: { model.showingGlowSettings = $0 }
        )) {
            EdgeGlowSettingsPopover(config: Binding(
                get: { model.settings.edgeGlow },
                set: { model.settings.edgeGlow = $0 }
            ))
        }
    }
}
