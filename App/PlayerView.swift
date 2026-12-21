import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LyromorphCore
import LyromorphVisuals

struct PlayerView: View {
    let model: AppModel
    let initialTransportFocus: PlayerTransportControl?
    @State private var presentation: PlayerPresentationState
    @State private var previewStartDate = Date()
    @State private var scrubbing = PlaybackScrubbing()
    @State private var immersiveControls = PlayerImmersiveControlsState()
    @State private var lastInteraction = Date()
    @State private var isPlayerActive = false
    @State private var isTransportFocused = false
    @State private var breathing = false
    @State private var focusedAuxiliaryControls: Set<PlayerControl> = []
    @State private var handledTestLyricsRequestID = 0
    @FocusState private var playerRootFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openSettings) private var openSettings

    init(
        model: AppModel,
        initialMode: PlayerViewMode = .card,
        initialTransportFocus: PlayerTransportControl? = nil
    ) {
        self.model = model
        self.initialTransportFocus = initialTransportFocus
        _presentation = State(initialValue: PlayerPresentationState(mode: initialMode))
    }

    var body: some View {
        GeometryReader { geometry in
            let frame = model.frameState(for: geometry.size)
            ZStack {
                if presentation.isPreviewing {
                    preview(size: geometry.size)
                } else {
                    switch presentation.mode {
                    case .card:
                        card(frame: frame)
                    case .immersive:
                        immersive(frame: frame)
                    case .lyrics:
                        lyrics(frame: frame)
                    }
                }
            }
            .animation(allowsMotion ? .easeInOut(duration: 0.25) : nil, value: presentation.mode)
            .onContinuousHover { _ in revealImmersiveControls() }
            .onTapGesture { revealImmersiveControls() }
            .focusable(presentation.mode == .immersive)
            .focused($playerRootFocused)
            .onKeyPress { key in
                guard presentation.mode == .immersive else { return .ignored }
                let controlsWereHidden = !immersiveControls.isVisible
                revealImmersiveControls()
                guard controlsWereHidden else { return .ignored }
                switch key.key {
                case .space:
                    model.transportActions().playPause()
                case .leftArrow:
                    model.transportActions().previous()
                case .rightArrow:
                    model.transportActions().next()
                default:
                    return .ignored
                }
                return .handled
            }
        }
        .background(model.frameState.palette.deepBackground.swiftUIColor)
        .onAppear {
            model.systemReduceMotion = reduceMotion
            isPlayerActive = true
            breathing = true
            model.setPlayerWindowVisible(true)
            if model.testLyricsRequestID != handledTestLyricsRequestID {
                handledTestLyricsRequestID = model.testLyricsRequestID
                startPreview()
            }
        }
        .onChange(of: model.testLyricsRequestID) { _, newValue in
            guard newValue != handledTestLyricsRequestID else { return }
            handledTestLyricsRequestID = newValue
            startPreview()
        }
        .onDisappear {
            isPlayerActive = false
            model.setPlayerWindowVisible(false)
            if immersiveControls.reveal() { NSCursor.unhide() }
        }
        .onChange(of: reduceMotion) { _, newValue in model.systemReduceMotion = newValue }
        .onChange(of: model.playback.track?.persistentID) { _, _ in scrubbing.reset() }
        .task(id: presentation.mode) {
            focusedAuxiliaryControls.removeAll()
            isTransportFocused = false
            guard presentation.mode == .immersive else {
                playerRootFocused = false
                if immersiveControls.reveal() { NSCursor.unhide() }
                return
            }
            revealImmersiveControls()
            while !Task.isCancelled && presentation.mode == .immersive {
                try? await Task.sleep(for: .milliseconds(500))
                if immersiveControls.hideIfNeeded(
                    idleTime: Date().timeIntervalSince(lastInteraction),
                    isScrubbing: scrubbing.position != nil,
                    hasFocusedControl: !focusedAuxiliaryControls.isEmpty || isTransportFocused
                ) {
                    playerRootFocused = true
                    NSCursor.hide()
                }
            }
        }
        .popover(isPresented: Binding(
            get: { model.showingGlowSettings },
            set: { model.showingGlowSettings = $0 }
        ), arrowEdge: .trailing) {
            VisualSettingsPanel(
                settings: Binding(
                    get: { model.settings },
                    set: { model.settings = $0 }
                ),
                onTestLyrics: {
                    Task { @MainActor in
                        model.showingGlowSettings = false
                        startPreview()
                    }
                },
                onAdvancedSettings: {
                    Task { @MainActor in
                        model.showingGlowSettings = false
                        NSApp.activate(ignoringOtherApps: true)
                        openSettings()
                    }
                }
            )
            .frame(height: 520)
        }
        .sheet(isPresented: Binding(
            get: { model.showingQuickSwitcher },
            set: { model.showingQuickSwitcher = $0 }
        )) {
            QuickSwitcherView(
                profiles: model.allSceneProfiles,
                onSelectProfile: { model.applySceneProfile($0) },
                onSelectTheme: { model.settings.selectedTheme = $0 },
                onDismiss: { model.showingQuickSwitcher = false }
            )
        }
        .background {
            Button("Quick Switcher") { model.presentQuickSwitcher() }
                .keyboardShortcut("k", modifiers: .command)
                .opacity(0)
                .accessibilityHidden(true)
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            handleLyricsDrop(providers: providers)
        }
    }

    private var allowsMotion: Bool {
        MotionPolicy.allowsAmbientMotion(
            systemReducedMotion: reduceMotion,
            userPaused: model.settings.ambientMotionPaused,
            isActive: isPlayerActive
        )
    }

    @ViewBuilder
    private func preview(size: CGSize) -> some View {
        if isPlayerActive && allowsMotion {
            TimelineView(.periodic(from: previewStartDate, by: PlayerPreviewTiming.frameInterval)) { context in
                previewStage(
                    at: PlayerPreviewTiming.position(
                        elapsed: context.date.timeIntervalSince(previewStartDate),
                        isVisible: isPlayerActive,
                        allowsMotion: allowsMotion
                    ),
                    size: size
                )
            }
        } else {
            previewStage(
                at: PlayerPreviewTiming.position(
                    elapsed: Date().timeIntervalSince(previewStartDate),
                    isVisible: isPlayerActive,
                    allowsMotion: allowsMotion
                ),
                size: size
            )
        }
    }

    private func previewStage(at position: TimeInterval, size: CGSize) -> some View {
        var state = SyntheticLyricsPreview.frameState(
            at: position,
            viewport: ViewportSize(width: size.width, height: size.height),
            typography: model.settings.typography
        )
        state.allowsAmbientMotion = isPlayerActive && allowsMotion
        state.palette = state.palette.applyingOverrides(
            autoSync: model.settings.autoSyncColors,
            lyricText: model.settings.lyricTextOverride,
            highlight: model.settings.highlightOverride,
            secondaryText: model.settings.secondaryTextOverride
        )
        return ZStack {
            PlayerLyricsStage(
                model: model,
                state: state,
                isActive: isPlayerActive,
                transport: TransportActions()
            )
            VStack {
                HStack {
                    Text("Preview — not Now Playing")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .background(.ultraThinMaterial, in: Capsule())
                        .accessibilityIdentifier("player.syntheticPreviewNotice")
                    Spacer()
                    Button("Close Preview", action: stopPreview)
                        .buttonStyle(.plain)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(16)
                Spacer()
            }
        }
        .foregroundStyle(.white)
    }

    private func startPreview() {
        guard !presentation.isPreviewing else { return }
        previewStartDate = Date()
        presentation.startPreview()
    }

    private func stopPreview() {
        presentation.stopPreview()
    }

    private func card(frame: VisualizerFrameState) -> some View {
        ZStack {
            frame.palette.deepBackground.swiftUIColor.ignoresSafeArea()
            PlayerArtwork(track: frame.playback.track, palette: frame.palette, contentMode: .fill)
                .blur(radius: 54)
                .opacity(0.28)
                .scaleEffect(1.18)
                .clipped()
                .allowsHitTesting(false)
            LinearGradient(
                colors: [.clear, frame.palette.deepBackground.swiftUIColor.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 13) {
                Spacer(minLength: 0)
                PlayerArtwork(track: frame.playback.track, palette: frame.palette, contentMode: .fill)
                    .frame(width: cardArtworkSize(for: frame), height: cardArtworkSize(for: frame))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(.white.opacity(0.14), lineWidth: 1)
                    }
                    .shadow(color: frame.palette.primary.swiftUIColor.opacity(0.35), radius: 32, y: 14)
                VStack(spacing: 4) {
                    Text(frame.playback.track?.title ?? "Nothing Playing")
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                    Text(frame.playback.track?.artist ?? "Play something in Apple Music")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                if let caption = activeCaption(in: frame) {
                    VStack(spacing: 2) {
                        Text(caption)
                            .font(.callout)
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)
                        if model.settings.showRomanization, let romanized = LyricRomanizer.romanize(caption) {
                            Text(romanized)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.55))
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 20)
                    .transition(.opacity)
                }
                if !model.importLyricsStatus.isEmpty {
                    Text(model.importLyricsStatus)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(.white.opacity(0.1), in: Capsule())
                        .lineLimit(1)
                }
                PlayerTransport(
                    model: model,
                    initialFocus: initialTransportFocus,
                    scrubbing: $scrubbing,
                    onInteraction: revealImmersiveControls,
                    onFocusChange: { focused in
                        isTransportFocused = focused
                        if focused { revealImmersiveControls() }
                    },
                    optionsMenu: { optionsMenu }
                )
                .padding(.horizontal, 12)
                lyricsPill
                bottomViewControls
                Spacer(minLength: 0)
            }
            .padding(.vertical, 12)
        }
        .foregroundStyle(.white)
    }

    private func immersive(frame: VisualizerFrameState) -> some View {
        ZStack {
            PlayerArtwork(track: frame.playback.track, palette: frame.palette, contentMode: .fill)
                .scaleEffect(breathing && allowsMotion ? 1.018 : 1)
                .animation(
                    allowsMotion ? .easeInOut(duration: 3.6).repeatForever(autoreverses: true) : nil,
                    value: breathing
                )
                .clipped()
                .ignoresSafeArea()
            LinearGradient(
                colors: [.black.opacity(0.2), .black.opacity(0.08), .black.opacity(0.76)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            RadialGradient(
                colors: [.clear, .black.opacity(0.52)],
                center: .center,
                startRadius: 80,
                endRadius: max(frame.viewport.width, frame.viewport.height) * 0.72
            )
            .ignoresSafeArea()

            VStack(spacing: 8) {
                Text(frame.playback.track?.title ?? "Nothing Playing")
                    .font(.title2.weight(.semibold))
                    .lineLimit(1)
                Text(frame.playback.track?.artist ?? "Play something in Apple Music")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
            }
            .padding(.horizontal, 24)
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 24)

            if immersiveControls.isVisible {
                VStack(spacing: 10) {
                    PlayerTransport(
                        model: model,
                        initialFocus: initialTransportFocus,
                        scrubbing: $scrubbing,
                        onInteraction: revealImmersiveControls,
                        onFocusChange: { focused in
                            isTransportFocused = focused
                            if focused { revealImmersiveControls() }
                        },
                        optionsMenu: { optionsMenu }
                    )
                    .padding(12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(.white.opacity(0.14))
                    }
                    HStack(spacing: 12) {
                        lyricsPill
                        PlayerViewModeButton(
                            title: "Card",
                            systemImage: "rectangle",
                            accessibilityLabel: "Show Card",
                            action: { presentation.showCard() },
                            onFocusChange: { updateAuxiliaryFocus(.card, focused: $0) }
                        )
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .foregroundStyle(.white)
    }

    private func lyrics(frame: VisualizerFrameState) -> some View {
        ZStack(alignment: .topTrailing) {
            PlayerLyricsStage(model: model, state: frame, isActive: isPlayerActive)
            Button {
                presentation.toggleLyrics()
            } label: {
                Label("Close Lyrics", systemImage: "xmark")
                    .labelStyle(.titleAndIcon)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Lyrics")
            .padding(16)
        }
    }

    private var lyricsPill: some View {
        PlayerLyricsButton(
            action: { presentation.toggleLyrics() },
            onFocusChange: { updateAuxiliaryFocus(.lyrics, focused: $0) }
        )
    }

    private var bottomViewControls: some View {
        HStack(spacing: 14) {
            PlayerSettingsButton(
                model: model,
                onFocusChange: { updateAuxiliaryFocus(.settings, focused: $0) }
            )
            Spacer()
            PlayerViewModeButton(
                title: "Card",
                systemImage: "rectangle",
                accessibilityLabel: "Show Card",
                action: { presentation.showCard() },
                onFocusChange: { updateAuxiliaryFocus(.card, focused: $0) }
            )
            PlayerViewModeButton(
                title: "Immersive",
                systemImage: "rectangle.expand.vertical",
                accessibilityLabel: "Show Immersive",
                action: { presentation.toggleImmersive() },
                onFocusChange: { updateAuxiliaryFocus(.immersive, focused: $0) }
            )
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, 16)
        .frame(minHeight: 34)
    }

    private var optionsMenu: some View {
        Menu {
            Button("Quick Switcher… (⌘K)") { model.presentQuickSwitcher() }
            Menu("Scene Profiles") {
                ForEach(model.allSceneProfiles) { profile in
                    Button(profile.name) { model.applySceneProfile(profile) }
                }
            }
            Divider()
            Menu("Lyric Sync (\(formattedLyricOffset(model.currentLyricTimingOffset)))") {
                Button("Earlier (-50 ms)") { model.adjustLyricTimingOffset(by: -CachedTrackData.timingOffsetStep) }
                Button("Later (+50 ms)") { model.adjustLyricTimingOffset(by: CachedTrackData.timingOffsetStep) }
                Button("Reset Offset (0 ms)") { model.resetLyricTimingOffset() }
                Divider()
                Button("Import Lyrics (.lrc/.ttml)…") { presentLyricsImportPanel(for: model) }
            }
            Toggle("Romanized Subtitles", isOn: Binding(
                get: { model.settings.showRomanization },
                set: { model.settings.showRomanization = $0 }
            ))
            Toggle("Diagnostics HUD", isOn: Binding(
                get: { model.settings.showDiagnosticsHUD },
                set: { model.settings.showDiagnosticsHUD = $0 }
            ))
            Divider()
            Menu("Theme") {
                ForEach(PresentationCatalog.availableSections, id: \.id) { section in
                    Section(section.title) {
                        ForEach(section.themes, id: \.self) { theme in
                            Button(theme.displayName) { model.settings.selectedTheme = theme }
                        }
                    }
                }
            }
            Menu("Display") {
                ForEach(DisplayMode.allCases, id: \.self) { mode in
                    Button(displayTitle(mode)) { model.selectDisplayMode(mode) }
                }
            }
            Button(model.settings.showsClock ? "Hide Clock" : "Show Clock") {
                model.settings.showsClock.toggle()
            }
            Button("Edge Glow Settings…") { model.presentGlowSettings() }
            Button(model.settings.ambientMotionPaused ? "Resume Motion" : "Pause Motion") {
                model.settings.ambientMotionPaused.toggle()
            }
            .disabled(reduceMotion)
            Button("Test Lyrics", action: startPreview)
            Picker("Backdrop", selection: Binding(
                get: { model.settings.backdropMode },
                set: { model.settings.backdropMode = $0 }
            )) {
                Text("Ambient").tag(MinimalBackdropMode.ambientCanvas)
                Text("Black").tag(MinimalBackdropMode.pureBlack)
            }
        } label: {
            Label("Options", systemImage: "ellipsis.circle")
                .labelStyle(.iconOnly)
                .frame(width: 36, height: 36)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .accessibilityLabel("Options")
    }

    private func activeCaption(in frame: VisualizerFrameState) -> String? {
        guard let lyrics = frame.lyrics,
              let index = LyricsTimeline.activeLine(in: lyrics, at: frame.playback.position) else { return nil }
        return lyrics.lines[index].text
    }

    private func handleLyricsDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            let url: URL?
            if let data = item as? Data {
                url = URL(dataRepresentation: data, relativeTo: nil)
            } else {
                url = item as? URL
            }
            guard let fileURL = url else { return }
            Task { @MainActor in
                await model.importLocalLyricsFromUI(url: fileURL)
            }
        }
        return true
    }

    private func cardArtworkSize(for frame: VisualizerFrameState) -> CGFloat {
        min(300, max(140, min(frame.viewport.width * 0.62, frame.viewport.height * 0.35)))
    }

    private func displayTitle(_ mode: DisplayMode) -> String {
        switch mode {
        case .single: "Single"
        case .mirrored: "Mirror"
        case .split: "Split"
        }
    }

    private func updateAuxiliaryFocus(_ control: PlayerControl, focused: Bool) {
        if focused {
            focusedAuxiliaryControls.insert(control)
            revealImmersiveControls()
        } else {
            focusedAuxiliaryControls.remove(control)
        }
    }

    private func revealImmersiveControls() {
        guard presentation.mode == .immersive else { return }
        lastInteraction = Date()
        if immersiveControls.reveal() { NSCursor.unhide() }
    }
}

enum PlayerPreviewTiming {
    static let frameInterval: TimeInterval = 1.0 / 30.0

    static func position(elapsed: TimeInterval, isVisible: Bool, allowsMotion: Bool) -> TimeInterval {
        guard isVisible, allowsMotion else { return 0 }
        return elapsed
    }
}

struct PlayerImmersiveControlsState {
    private(set) var isVisible = true
    private var cursorHidden = false

    @discardableResult
    mutating func reveal() -> Bool {
        isVisible = true
        defer { cursorHidden = false }
        return cursorHidden
    }

    @discardableResult
    mutating func hideIfNeeded(idleTime: TimeInterval, isScrubbing: Bool, hasFocusedControl: Bool) -> Bool {
        guard isVisible, HUDAutoHidePolicy.shouldHide(
            idleTime: idleTime,
            isScrubbing: isScrubbing,
            hasFocusedControl: hasFocusedControl
        ) else { return false }
        isVisible = false
        cursorHidden = true
        return true
    }
}

private enum PlayerControl: Hashable {
    case lyrics, settings, card, immersive
}

enum PlayerTransportControl: Hashable {
    case favorite, previous, playPause, next, options, scrubber
}

private struct PlayerTransport<Options: View>: View {
    let model: AppModel
    let initialFocus: PlayerTransportControl?
    @Binding var scrubbing: PlaybackScrubbing
    let onInteraction: () -> Void
    let onFocusChange: (Bool) -> Void
    @ViewBuilder let optionsMenu: Options
    @FocusState private var focusedControl: PlayerTransportControl?

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 10) {
                PlayerFavoriteButton(model: model)
                    .focusable()
                    .focused($focusedControl, equals: .favorite)
                    .onKeyPress { key in
                        guard key.key == .space else { return .ignored }
                        guard model.playback.track != nil, !model.isFavoriteWritePending else { return .handled }
                        model.transportActions().toggleFavorite()
                        return .handled
                    }
                Button("Previous", systemImage: "backward.fill", action: model.transportActions().previous)
                    .labelStyle(.iconOnly)
                    .accessibilityLabel("Previous track")
                    .focusable()
                    .focused($focusedControl, equals: .previous)
                    .onKeyPress { key in
                        guard key.key == .leftArrow else { return .ignored }
                        model.transportActions().previous()
                        return .handled
                    }
                Button(model.isPlaying ? "Pause" : "Play", systemImage: model.isPlaying ? "pause.fill" : "play.fill") {
                    model.transportActions().playPause()
                }
                .labelStyle(.iconOnly)
                .font(.title3)
                .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
                .focusable()
                .focused($focusedControl, equals: .playPause)
                Button("Next", systemImage: "forward.fill", action: model.transportActions().next)
                    .labelStyle(.iconOnly)
                    .accessibilityLabel("Next track")
                    .focusable()
                    .focused($focusedControl, equals: .next)
                    .onKeyPress { key in
                        guard key.key == .rightArrow else { return .ignored }
                        model.transportActions().next()
                        return .handled
                    }
                optionsMenu
                    .focusable()
                    .focused($focusedControl, equals: .options)
            }
            .buttonStyle(PlayerTransportButtonStyle())
            .frame(minHeight: 44)

            if model.playback.duration > 0 {
                HStack(spacing: 8) {
                    Text(formatPlaybackTime(scrubbing.position ?? model.playback.position))
                    Slider(
                        value: Binding(
                            get: { scrubbing.position ?? model.playback.position },
                            set: {
                                scrubbing.update($0)
                                onInteraction()
                            }
                        ),
                        in: 0...max(1, model.playback.duration),
                        onEditingChanged: { editing in
                            if !editing {
                                completeScrubbing(&scrubbing, using: model.transportActions().seek)
                            }
                            onInteraction()
                        }
                    )
                    .accessibilityLabel("Playback position")
                    .accessibilityValue("\(formatPlaybackTime(scrubbing.position ?? model.playback.position)) of \(formatPlaybackTime(model.playback.duration))")
                    .focusable()
                    .focused($focusedControl, equals: .scrubber)
                    Text(formatPlaybackTime(model.playback.duration))
                }
                .font(.caption2.monospaced())
                .foregroundStyle(.white.opacity(0.65))
            }
        }
        .onChange(of: focusedControl) { _, control in
            onFocusChange(control != nil)
            if control != nil { onInteraction() }
        }
        .onKeyPress { key in
            guard focusedControl == .scrubber else { return .ignored }
            let adjustment: TimeInterval
            switch key.key {
            case .leftArrow: adjustment = -1
            case .rightArrow: adjustment = 1
            default: return .ignored
            }
            let position = scrubbing.position ?? model.playback.position
            let adjustedPosition = min(model.playback.duration, max(0, position + adjustment))
            model.transportActions().seek(adjustedPosition)
            scrubbing.reset()
            onInteraction()
            return .handled
        }
        .task {
            if let initialFocus { focusedControl = initialFocus }
        }
    }
}

struct PlayerFavoriteButton: View {
    let model: AppModel

    var body: some View {
        Button(action: model.transportActions().toggleFavorite) {
            Image(systemName: model.playback.track?.isFavorited == true ? "heart.fill" : "heart")
                .foregroundStyle(model.playback.track?.isFavorited == true ? .pink : .white)
        }
        .accessibilityLabel(model.playback.track?.isFavorited == true ? "Remove Favorite" : "Favorite")
        .accessibilityValue(model.playback.track?.isFavorited == true ? "On" : "Off")
        .disabled(model.playback.track == nil || model.isFavoriteWritePending)
    }
}

struct PlayerLyricsButton: View {
    let action: () -> Void
    var onFocusChange: (Bool) -> Void = { _ in }
    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            Label("Lyrics", systemImage: "quote.bubble")
                .padding(.horizontal, 16)
                .frame(minHeight: 34)
                .background(.white.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Lyrics")
        .focusable()
        .focused($focused)
        .onChange(of: focused) { _, focused in onFocusChange(focused) }
    }
}

struct PlayerSettingsButton: View {
    let model: AppModel
    var onFocusChange: (Bool) -> Void = { _ in }
    @FocusState private var focused: Bool

    var body: some View {
        Button("Settings", systemImage: "gearshape") {
            model.presentGlowSettings()
        }
        .accessibilityLabel("Settings")
        .focusable()
        .focused($focused)
        .onChange(of: focused) { _, focused in onFocusChange(focused) }
    }
}

private struct PlayerViewModeButton: View {
    let title: String
    let systemImage: String
    let accessibilityLabel: String
    let action: () -> Void
    let onFocusChange: (Bool) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        Button(title, systemImage: systemImage, action: action)
            .accessibilityLabel(accessibilityLabel)
            .focusable()
            .focused($focused)
            .onChange(of: focused) { _, focused in onFocusChange(focused) }
    }
}

struct PlayerLyricsStage: View {
    let model: AppModel
    let state: VisualizerFrameState
    let isActive: Bool
    let transport: TransportActions?

    var theme: VisualizerThemeKind { model.settings.selectedTheme }

    init(model: AppModel, state: VisualizerFrameState, isActive: Bool, transport: TransportActions? = nil) {
        self.model = model
        self.state = state
        self.isActive = isActive
        self.transport = transport
    }

    var body: some View {
        VisualizerStageView(
            state: state,
            theme: theme,
            backdropMode: Binding(
                get: { model.settings.backdropMode },
                set: { model.settings.backdropMode = $0 }
            ),
            transport: transport ?? model.transportActions(),
            isActive: isActive,
            motionPaused: model.settings.ambientMotionPaused,
            displayMode: model.settings.displayMode,
            onDisplayModeSelected: { mode in Task { @MainActor in model.selectDisplayMode(mode) } },
            onThemeSelected: { theme in Task { @MainActor in model.settings.selectedTheme = theme } },
            onToggleClock: { Task { @MainActor in model.settings.showsClock.toggle() } },
            onGlowSettings: { Task { @MainActor in model.presentGlowSettings() } },
            onToggleMotion: { Task { @MainActor in model.settings.ambientMotionPaused.toggle() } }
        )
        .accessibilityIdentifier("player.lyricsVisualizer.\(theme.rawValue)")
    }
}

private struct PlayerTransportButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: 36, minHeight: 36)
            .background(.white.opacity(configuration.isPressed ? 0.2 : 0.07), in: Circle())
            .opacity(configuration.isPressed ? 0.68 : 1)
    }
}

private struct PlayerArtwork: View {
    let track: TrackMetadata?
    let palette: ColorPalette
    let contentMode: ContentMode

    var body: some View {
        if let data = track?.artworkData, let image = NSImage(data: data) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: contentMode)
                .accessibilityLabel("Album artwork for \(track?.title ?? "current track")")
        } else {
            RoundedRectangle(cornerRadius: 0)
                .fill(palette.secondary.swiftUIColor.gradient)
                .overlay {
                    Image(systemName: "music.note")
                        .font(.system(size: 52, weight: .light))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .accessibilityLabel("Album artwork placeholder for \(track?.title ?? "current track")")
        }
    }
}
