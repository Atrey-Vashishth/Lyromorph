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
    public var showsDedicatedControls: Bool
    public var diagnosticsTopPadding: CGFloat
    public var diagnosticsAlignment: Alignment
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
        showsDedicatedControls: Bool = true,
        diagnosticsTopPadding: CGFloat = 16,
        diagnosticsAlignment: Alignment = .topLeading,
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
        self.showsDedicatedControls = showsDedicatedControls
        self.diagnosticsTopPadding = diagnosticsTopPadding
        self.diagnosticsAlignment = diagnosticsAlignment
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
            if showsDedicatedControls && DedicatedControlsPolicy.usesSharedOverlay(for: theme) {
                DedicatedControlsOverlay(
                    displayMode: displayMode,
                    activeTheme: theme,
                    onDisplayModeSelected: onDisplayModeSelected,
                    onThemeSelected: onThemeSelected
                )
                .equatable()
            }
            if effectiveState.showsClock && theme != .minimalCanvas {
                LockScreenClockOverlay(palette: effectiveState.palette)
                    .allowsHitTesting(false)
            }
            if (effectiveState.showRomanization && activeRomanizedLine != nil) ||
                (effectiveState.showTranslation && activeTranslatedLine != nil) {
                VStack {
                    Spacer()
                    VStack(spacing: 4) {
                        if effectiveState.showRomanization, let romanized = activeRomanizedLine {
                            Text(romanized)
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.9))
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("romanized-lyric-subtitle")
                        }
                        if effectiveState.showTranslation, let translated = activeTranslatedLine {
                            Text(translated)
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(effectiveState.resolvedArtworkPalette.highlight.swiftUIColor.opacity(0.95))
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("translated-lyric-subtitle")
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(.black.opacity(0.55))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                    )
                    .padding(.horizontal, 24)
                    .padding(
                        .bottom,
                        (showsDedicatedControls && DedicatedControlsPolicy.usesSharedOverlay(for: theme))
                            ? max(82.0, CGFloat(effectiveState.safeArea.bottom) + 74.0)
                            : max(24.0, CGFloat(effectiveState.safeArea.bottom) + 20.0)
                    )
                }
                .allowsHitTesting(false)
            }
            if effectiveState.showDiagnosticsHUD, let diagnostics = effectiveState.diagnostics {
                VStack {
                    HStack {
                        if diagnosticsAlignment == .topTrailing {
                            Spacer()
                        }
                        DiagnosticsOverlayView(snapshot: diagnostics)
                            .padding(.top, max(diagnosticsTopPadding, CGFloat(effectiveState.safeArea.top) + 12.0))
                            .padding(.horizontal, 16)
                        if diagnosticsAlignment != .topTrailing {
                            Spacer()
                        }
                    }
                    Spacer()
                }
                .allowsHitTesting(false)
            }
            MetalEdgeGlowView(state: effectiveState, isActive: isActive)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
        .animation(effectiveState.allowsAmbientMotion ? .easeInOut(duration: 0.45) : nil, value: theme)
    }

    private var activeRomanizedLine: String? {
        guard let lyrics = effectiveState.lyrics,
              lyrics.quality != .instrumental,
              let lineIndex = LyricsTimeline.activeLine(in: lyrics, at: effectiveState.playback.position),
              lineIndex < lyrics.lines.count else {
            return nil
        }
        return LyricRomanizer.romanize(lyrics.lines[lineIndex].text)
    }

    private var activeTranslatedLine: String? {
        guard let lyrics = effectiveState.lyrics,
              lyrics.quality != .instrumental,
              let lineIndex = LyricsTimeline.activeLine(in: lyrics, at: effectiveState.playback.position),
              let translated = effectiveState.translatedLines[lineIndex],
              !translated.isEmpty else {
            return nil
        }
        return translated
    }

    @ViewBuilder private var themeView: some View {
        if theme != .minimalCanvas,
           let lyrics = effectiveState.lyrics,
           lyrics.quality == .unsynced,
           !lyrics.lines.isEmpty {
            UnsyncedLyricsView(lyrics: lyrics, state: effectiveState)
        } else {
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
}

#if DEBUG
#Preview("Stage") {
    VisualizerStageView(state: .previewFastVocals, theme: .constellation)
        .frame(width: 1_200, height: 750)
}
#endif
