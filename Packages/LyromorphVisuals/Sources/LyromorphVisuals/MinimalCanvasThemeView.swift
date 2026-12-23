import AppKit
import SwiftUI
import LyromorphCore

public struct MinimalCanvasThemeView: VisualizerTheme {
    public let id = "minimal-canvas"
    public let displayName = "Minimal / Canvas"
    public let state: VisualizerFrameState
    public var backdropMode: Binding<MinimalBackdropMode>
    public var transport: TransportActions
    public var isActive: Bool
    public var motionPaused: Bool
    public var motionControlEnabled: Bool
    public var displayMode: DisplayMode
    public var onDisplayModeSelected: @Sendable (DisplayMode) -> Void
    public var onThemeSelected: @Sendable (VisualizerThemeKind) -> Void
    public var onToggleClock: @Sendable () -> Void
    public var onGlowSettings: @Sendable () -> Void
    public var onToggleMotion: @Sendable () -> Void

    @State private var controlsVisible = true
    @State private var lastInteraction = Date()
    @State private var scrubbing = PlaybackScrubbing()
    @FocusState private var focusedControl: HUDControl?

    public init(
        state: VisualizerFrameState,
        backdropMode: Binding<MinimalBackdropMode> = .constant(.ambientCanvas),
        transport: TransportActions = TransportActions(),
        isActive: Bool = true,
        motionPaused: Bool = false,
        motionControlEnabled: Bool = true,
        displayMode: DisplayMode = .single,
        onDisplayModeSelected: @escaping @Sendable (DisplayMode) -> Void = { _ in },
        onThemeSelected: @escaping @Sendable (VisualizerThemeKind) -> Void = { _ in },
        onToggleClock: @escaping @Sendable () -> Void = {},
        onGlowSettings: @escaping @Sendable () -> Void = {},
        onToggleMotion: @escaping @Sendable () -> Void = {}
    ) {
        self.state = state
        self.backdropMode = backdropMode
        self.transport = transport
        self.isActive = isActive
        self.motionPaused = motionPaused
        self.motionControlEnabled = motionControlEnabled
        self.displayMode = displayMode
        self.onDisplayModeSelected = onDisplayModeSelected
        self.onThemeSelected = onThemeSelected
        self.onToggleClock = onToggleClock
        self.onGlowSettings = onGlowSettings
        self.onToggleMotion = onToggleMotion
    }

    public var body: some View {
        ZStack {
            if backdropMode.wrappedValue == .pureBlack {
                Color.black.ignoresSafeArea()
            } else {
                LinearGradient(
                    colors: [.black.opacity(0.18), .black.opacity(0.55)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
            VStack(spacing: 22) {
                artwork
                    .frame(width: artworkSize, height: artworkSize)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
                    )
                    .shadow(color: state.palette.primary.swiftUIColor.opacity(0.4), radius: 44, y: 16)
                VStack(spacing: 7) {
                    Text(state.playback.track?.title ?? "Nothing Playing")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    Text(state.playback.track?.artist ?? "Open Apple Music or Spotify to begin")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }
                if let caption = activeCaption {
                    Text(caption)
                        .font(TypographyResolver.font(points: 16, weight: .medium, settings: state.typography))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 40)
            .offset(y: controlsVisible ? -45 : 0)

            if controlsVisible {
                controls
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 32)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(state.allowsAmbientMotion ? .smooth(duration: 0.3) : nil, value: controlsVisible)
        .onContinuousHover { _ in revealControls() }
        .onTapGesture { revealControls() }
        .onKeyPress { _ in
            revealControls()
            return .ignored
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                if HUDAutoHidePolicy.shouldHide(
                    idleTime: Date().timeIntervalSince(lastInteraction),
                    isScrubbing: scrubbing.position != nil,
                    hasFocusedControl: focusedControl != nil
                ) {
                    controlsVisible = false
                    NSCursor.hide()
                }
            }
        }
        .onDisappear { NSCursor.unhide() }
        .onChange(of: state.playback.track?.persistentID) { _, _ in scrubbing.reset() }
    }

    @ViewBuilder private var artwork: some View {
        if let data = state.playback.track?.artworkData, let image = NSImage(data: data) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .accessibilityLabel("Album artwork for \(state.playback.track?.title ?? "current track")")
        } else {
            RoundedRectangle(cornerRadius: 18)
                .fill(state.palette.secondary.swiftUIColor.gradient)
                .overlay(Image(systemName: "music.note").font(.system(size: 64)).foregroundStyle(.white.opacity(0.65)))
                .accessibilityLabel("Album artwork placeholder for \(state.playback.track?.title ?? "current track")")
        }
    }

    private var artworkSize: CGFloat {
        min(430, max(220, min(state.viewport.width, state.viewport.height) * 0.42))
    }

    private var activeCaption: String? {
        guard let lyrics = state.lyrics, let index = LyricsTimeline.activeLine(in: lyrics, at: state.playback.position) else { return nil }
        return lyrics.lines[index].text
    }

    private var controls: some View {
        VStack(spacing: 16) {
            HStack(spacing: 22) {
                Button(action: transport.previous) { Image(systemName: "backward.fill") }
                    .accessibilityLabel("Previous track")
                    .keyboardShortcut(.leftArrow, modifiers: [])
                    .focused($focusedControl, equals: .previous)
                Button(action: transport.playPause) {
                    Image(systemName: state.playback.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 50, height: 50)
                        .background(.white, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.playback.isPlaying ? "Pause" : "Play")
                .keyboardShortcut(.space, modifiers: [])
                .focused($focusedControl, equals: .playPause)
                Button(action: transport.next) { Image(systemName: "forward.fill") }
                    .accessibilityLabel("Next track")
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .focused($focusedControl, equals: .next)
            }
            .buttonStyle(LyromorphTransportButtonStyle())
            .font(.system(size: 17))
            .foregroundStyle(.white)

            HStack(spacing: 10) {
                Text(formatPlaybackTime(scrubbing.position ?? state.playback.position))
                Slider(
                    value: Binding(
                        get: { scrubbing.position ?? state.playback.position },
                        set: { scrubbing.update($0); revealControls() }
                    ),
                    in: 0...max(1, state.playback.duration),
                    onEditingChanged: { editing in
                        if !editing { completeScrubbing(&scrubbing, using: transport.seek) }
                    }
                )
                .accessibilityLabel("Playback position")
                .accessibilityValue("\(formatPlaybackTime(scrubbing.position ?? state.playback.position)) of \(formatPlaybackTime(state.playback.duration))")
                .focused($focusedControl, equals: .scrubber)
                Text(formatPlaybackTime(state.playback.duration))
            }
            .font(.system(size: 11, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.75))
            .frame(width: min(480, state.viewport.width * 0.55))

            HStack(spacing: 12) {
                Menu {
                    ForEach(PresentationCatalog.availableSections, id: \.id) { section in
                        Section(section.title) {
                            ForEach(section.themes, id: \.self) { theme in
                                Button(theme.displayName) { onThemeSelected(theme) }
                            }
                        }
                    }
                } label: {
                    Label("Theme", systemImage: "sparkles")
                        .padding(.horizontal, 10)
                        .frame(minHeight: 28)
                        .background(.white.opacity(0.08), in: Capsule())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .focused($focusedControl, equals: .themeMenu)
                DisplayModeMenu(selection: displayMode, onSelect: onDisplayModeSelected)
                    .focused($focusedControl, equals: .displayMode)
                Button("Clock", action: onToggleClock)
                    .accessibilityLabel("Toggle clock")
                    .focused($focusedControl, equals: .clock)
                Button("Edge Glow", action: onGlowSettings)
                    .accessibilityLabel("Edge glow settings")
                    .focused($focusedControl, equals: .glow)
                Button(motionPaused ? "Resume motion" : "Pause motion", action: onToggleMotion)
                    .accessibilityHint("Controls ambient visual animation")
                    .disabled(!motionControlEnabled)
                    .focused($focusedControl, equals: .motion)
                Picker("Backdrop", selection: backdropMode) {
                    Text("Ambient").tag(MinimalBackdropMode.ambientCanvas)
                    Text("Black").tag(MinimalBackdropMode.pureBlack)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
                .focused($focusedControl, equals: .backdrop)
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.white.opacity(0.85))
            .frame(minHeight: 32)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.black.opacity(0.45))
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.14)))
        .environment(\.colorScheme, .dark)
        .onChange(of: focusedControl) { _, control in
            if control != nil { revealControls() }
        }
    }

    private func revealControls() {
        lastInteraction = Date()
        controlsVisible = true
        NSCursor.unhide()
    }

}

private enum HUDControl: Hashable {
    case previous, playPause, next, scrubber, themeMenu, displayMode, clock, glow, motion, backdrop
}

private struct LyromorphTransportButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: 44, height: 44)
            .background(.white.opacity(configuration.isPressed ? 0.18 : 0.06), in: Circle())
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

#if DEBUG
#Preview("Minimal Ambient") {
    MinimalCanvasThemeView(state: .previewFastVocals, backdropMode: .constant(.ambientCanvas))
        .frame(width: 1_200, height: 750)
}

#Preview("Minimal Pure Black") {
    MinimalCanvasThemeView(state: .previewFastVocals, backdropMode: .constant(.pureBlack))
        .frame(width: 1_200, height: 750)
}
#endif
