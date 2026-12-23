import SwiftUI
import LyromorphCore
import LyromorphVisuals

struct VisualizerWindowView: View {
    let model: AppModel
    let context: DisplayRenderContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: AppModel, context: DisplayRenderContext) {
        self.model = model
        self.context = context
    }

    private var activeAssignment: DisplayAssignment {
        let config = model.resolvedDisplayConfiguration()
        if config.mirrored {
            return config.mirroredAssignment
        }
        return config.independentAssignments[context.displayID] ?? context.assignment
    }

    var body: some View {
        GeometryReader { geometry in
            let isScreensaver = model.lifecycle == .screensaverActive
            let assignment = activeAssignment
            var frame = model.frameState(for: geometry.size)
            let _ = {
                frame.backgroundMode = assignment.backgroundMode
                frame.safeArea = context.safeArea
            }()
            if ScreensaverPolicy.shouldPresentClockOnly(
                isScreensaver: isScreensaver,
                isPlaying: model.isPlaying,
                playerEnabled: model.settings.screensaverPlayerEnabled,
                showsClock: model.settings.showsClock
            ) {
                ZStack {
                    Color.black.ignoresSafeArea()
                    LockScreenClockOverlay(palette: frame.palette)
                }
            } else if isScreensaver && !model.settings.screensaverPlayerEnabled {
                Color.black.ignoresSafeArea()
                    .accessibilityLabel("Lyromorph screensaver")
            } else {
                VisualizerStageView(
                    state: frame,
                    theme: assignment.theme,
                    backdropMode: Binding(
                        get: { assignment.backgroundMode == .pureBlack ? .pureBlack : .ambientCanvas },
                        set: { newBackdrop in
                            let mode: BackgroundMode = newBackdrop == .pureBlack ? .pureBlack : .ambientMesh
                            model.setDisplayBackground(mode, for: context.displayID)
                        }
                    ),
                    transport: model.transportActions(),
                    isActive: model.isVisible,
                    motionPaused: model.settings.ambientMotionPaused,
                    displayMode: model.settings.displayMode,
                    showsDedicatedControls: !isScreensaver,
                    onDisplayModeSelected: { mode in Task { @MainActor in model.selectDisplayMode(mode) } },
                    onThemeSelected: { theme in Task { @MainActor in model.setDisplayTheme(theme, for: context.displayID) } },
                    onToggleClock: { Task { @MainActor in model.settings.showsClock.toggle() } },
                    onGlowSettings: { Task { @MainActor in model.presentGlowSettings() } },
                    onToggleMotion: { Task { @MainActor in model.settings.ambientMotionPaused.toggle() } }
                )
                .background(DedicatedBackgroundPolicy.background(
                    isClockOnly: assignment.backgroundMode == .pureBlack,
                    palette: frame.palette
                ).swiftUIColor)
            }
        }
        .environment(\.colorScheme, .dark)
        .modifier(ConditionalLyricTranslationModifier(
            model: model,
            isEnabled: !model.isPlayerWindowVisible && !model.settings.floatingLyrics.isEnabled
        ))
        .onAppear { model.systemReduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, newValue in model.systemReduceMotion = newValue }
    }
}
