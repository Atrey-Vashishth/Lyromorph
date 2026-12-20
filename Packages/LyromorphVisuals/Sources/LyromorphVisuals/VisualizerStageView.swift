import SwiftUI
import LyromorphCore

public struct VisualizerStageView: View {
    public var state: VisualizerFrameState
    public var theme: VisualizerThemeKind
    public var backdropMode: Binding<MinimalBackdropMode>
    public var transport: TransportActions
    public var isActive: Bool
    public var motionPaused: Bool
    public var displayMode: DisplayMode
    public var onDisplayModeSelected: @Sendable (DisplayMode) -> Void
    public var onThemeSelected: @Sendable (VisualizerThemeKind) -> Void
    public var onToggleClock: @Sendable () -> Void
    public var onGlowSettings: @Sendable () -> Void
    public var onToggleMotion: @Sendable () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        state: VisualizerFrameState,
        theme: VisualizerThemeKind = .constellation,
        backdropMode: Binding<MinimalBackdropMode> = .constant(.ambientCanvas),
        transport: TransportActions = TransportActions(),
        isActive: Bool = true,
        motionPaused: Bool = false,
        displayMode: DisplayMode = .single,
        onDisplayModeSelected: @escaping @Sendable (DisplayMode) -> Void = { _ in },
        onThemeSelected: @escaping @Sendable (VisualizerThemeKind) -> Void = { _ in },
        onToggleClock: @escaping @Sendable () -> Void = {},
        onGlowSettings: @escaping @Sendable () -> Void = {},
        onToggleMotion: @escaping @Sendable () -> Void = {}
    ) {
        self.state = state
        self.theme = theme
        self.backdropMode = backdropMode
        self.transport = transport
        self.isActive = isActive
        self.motionPaused = motionPaused
        self.displayMode = displayMode
        self.onDisplayModeSelected = onDisplayModeSelected
        self.onThemeSelected = onThemeSelected
        self.onToggleClock = onToggleClock
        self.onGlowSettings = onGlowSettings
        self.onToggleMotion = onToggleMotion
    }

    private var effectiveState: VisualizerFrameState {
        var state = state
        state.allowsAmbientMotion = MotionPolicy.allowsAmbientMotion(
            systemReducedMotion: reduceMotion,
            userPaused: !state.allowsAmbientMotion,
            isActive: isActive
        )
        return state
    }

    public var body: some View {
        ZStack {
            UniversalBackgroundView(state: effectiveState, isActive: isActive)
                .ignoresSafeArea()
            themeView
                .transition(.opacity)
            if DedicatedControlsPolicy.usesSharedOverlay(for: theme) {
                DedicatedControlsOverlay(
                    displayMode: displayMode,
                    onDisplayModeSelected: onDisplayModeSelected,
                    onThemeSelected: onThemeSelected
                )
            }
            if effectiveState.showsClock && theme != .minimalCanvas {
                LockScreenClockOverlay(palette: effectiveState.palette)
                    .allowsHitTesting(false)
            }
            MetalEdgeGlowView(state: effectiveState, isActive: isActive)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .animation(effectiveState.allowsAmbientMotion ? .easeInOut(duration: 0.45) : nil, value: theme)
    }

    @ViewBuilder private var themeView: some View {
        switch theme {
        case .constellation:
            ConstellationThemeView(state: effectiveState)
        case .kineticTypography:
            KineticTypographyThemeView(state: effectiveState)
        case .messagesMap:
            MessagesMapThemeView(state: effectiveState)
        case .minimalCanvas:
            MinimalCanvasThemeView(
                state: effectiveState,
                backdropMode: backdropMode,
                transport: transport,
                isActive: isActive,
                motionPaused: motionPaused,
                motionControlEnabled: !reduceMotion,
                displayMode: displayMode,
                onDisplayModeSelected: onDisplayModeSelected,
                onThemeSelected: onThemeSelected,
                onToggleClock: onToggleClock,
                onGlowSettings: onGlowSettings,
                onToggleMotion: onToggleMotion
            )
        default:
            LyricPresentationView(style: theme, state: effectiveState)
        }
    }
}

#if DEBUG
#Preview("Stage") {
    VisualizerStageView(state: .previewFastVocals, theme: .constellation)
        .frame(width: 1_200, height: 750)
}
#endif
