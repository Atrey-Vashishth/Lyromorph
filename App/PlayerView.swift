import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LyromorphCore
import LyromorphVisuals

private let oledBaseColor = Color(red: 0.04, green: 0.04, blue: 0.042)

struct PlayerView: View {
    let model: AppModel
    let initialTransportFocus: PlayerTransportControl?
    @State private var presentation: PlayerPresentationState
    @State private var lyricsDisplayStyle: LyricsDisplayStyle = .visual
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
        .background(oledBaseColor)
        .environment(\.colorScheme, .dark)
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
                    await Task.yield()
                    if !immersiveControls.isVisible, presentation.mode == .immersive {
                        playerRootFocused = true
                    }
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
                activeTheme: model.settings.selectedTheme,
                onSelectProfile: { model.applySceneProfile($0) },
                onSelectTheme: { model.settings.selectedTheme = $0 },
                onDismiss: { model.showingQuickSwitcher = false }
            )
        }
        .sheet(isPresented: Binding(
            get: { model.showingLyricCardExporter },
            set: {
                model.showingLyricCardExporter = $0
                if !$0 { model.cardExportOverrideQuote = nil }
            }
        )) {
            let currentFrame = model.frameState(for: CGSize(width: 800, height: 600))
            let quote = model.cardExportOverrideQuote
            let cardTrack: TrackMetadata? = quote.map {
                TrackMetadata(
                    persistentID: $0.trackID,
                    title: $0.trackTitle,
                    artist: $0.artist,
                    album: $0.album,
                    duration: currentFrame.playback.track?.persistentID == $0.trackID ? (currentFrame.playback.track?.duration ?? 0) : 0,
                    artworkData: currentFrame.playback.track?.persistentID == $0.trackID ? currentFrame.playback.track?.artworkData : nil
                )
            } ?? currentFrame.playback.track
            let activeLineIdx = currentFrame.lyrics.flatMap { LyricsTimeline.activeLine(in: $0, at: currentFrame.playback.position) }
            LyricCardExportSheet(
                track: cardTrack,
                lyrics: currentFrame.lyrics,
                palette: currentFrame.resolvedArtworkPalette,
                typography: model.settings.typography,
                initialSelectedLineIndex: activeLineIdx,
                overrideLines: quote.map { [$0.text] },
                onDismiss: {
                    model.cardExportOverrideQuote = nil
                    model.showingLyricCardExporter = false
                }
            )
        }
        .sheet(isPresented: Binding(
            get: { model.showingLyricJournal },
            set: { model.showingLyricJournal = $0 }
        )) {
            LyricJournalView(
                quotes: model.savedQuotes,
                history: model.listeningHistory,
                currentTrackID: model.playback.track?.persistentID,
                onSeek: { position in
                    model.transportActions().seek(position)
                },
                onExportQuote: { quote in
                    model.exportQuoteAsCard(quote)
                },
                onDeleteQuote: { id in
                    model.deleteSavedQuote(id: id)
                },
                onClearHistory: {
                    model.clearListeningHistory()
                },
                onDismiss: { model.showingLyricJournal = false }
            )
        }
        .sheet(isPresented: Binding(
            get: { model.showingTapToTimeEditor },
            set: { model.showingTapToTimeEditor = $0 }
        )) {
            let currentFrame = model.frameState(for: CGSize(width: 800, height: 600))
            TapToTimeEditorView(
                trackTitle: currentFrame.playback.track?.title ?? "Current Track",
                trackDuration: currentFrame.playback.duration,
                initialLines: currentFrame.lyrics?.lines.map(\.text) ?? [],
                currentPosition: { model.playback.position },
                isPlaying: model.isPlaying,
                onTogglePlayPause: { model.transportActions().playPause() },
                onSave: { timed in
                    Task { await model.saveTapToTimeLyrics(timed) }
                },
                onDismiss: { model.showingTapToTimeEditor = false }
            )
        }
        .sheet(isPresented: Binding(
            get: { model.showingLyricsVersionPicker },
            set: { model.showingLyricsVersionPicker = $0 }
        )) {
            LyricsVersionPickerView(
                trackTitle: model.playback.track?.title ?? "Current Track",
                candidates: model.alternateLyricsCandidates,
                isLoading: model.isLoadingAlternateLyrics,
                onSelect: { candidate in
                    Task { await model.selectLyricsCandidate(candidate) }
                },
                onRefresh: {
                    Task { await model.fetchAlternateLyricsCandidates() }
                },
                onDismiss: { model.showingLyricsVersionPicker = false }
            )
        }
        .modifier(LyricTranslationModifier(model: model))
        .background {
            Group {
                Button("Quick Switcher") { model.presentQuickSwitcher() }
                    .keyboardShortcut("k", modifiers: .command)
                Button("Export Lyric Card") { model.presentLyricCardExporter() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                Button("Bookmark Lyric Line") { _ = model.bookmarkCurrentLyricLine() }
                    .keyboardShortcut("b", modifiers: .command)
                Button("Lyrics Earlier") {
                    model.adjustLyricTimingOffset(by: -CachedTrackData.timingOffsetStep)
                }
                .keyboardShortcut("[", modifiers: [])
                Button("Lyrics Later") {
                    model.adjustLyricTimingOffset(by: CachedTrackData.timingOffsetStep)
                }
                .keyboardShortcut("]", modifiers: [])
                Button("Reset Lyric Sync") { model.resetLyricTimingOffset() }
                    .keyboardShortcut("\\", modifiers: [])
            }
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

    // MARK: - Unified Top Chrome

    private func topChromeBar(isWide: Bool) -> some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: 68, height: 1)
                .allowsHitTesting(false)
            Spacer(minLength: 4)
            modeSwitcher(compact: !isWide)
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                PlayerIconCircleButton(
                    systemImage: "magnifyingglass",
                    accessibilityLabel: "Quick Switcher",
                    tooltip: "Quick Switcher (⌘K)",
                    action: { model.presentQuickSwitcher() }
                )
                PlayerIconCircleButton(
                    systemImage: "slider.horizontal.3",
                    accessibilityLabel: "Visual Settings",
                    tooltip: "Visual Settings",
                    action: { model.presentGlowSettings() }
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private func modeSwitcher(compact: Bool) -> some View {
        HStack(spacing: 2) {
            modeSegmentButton(
                title: "Card",
                systemImage: "rectangle",
                isActive: presentation.mode == .card,
                compact: compact,
                accessibilityLabel: "Show Card",
                control: .card,
                action: { presentation.showCard() }
            )
            modeSegmentButton(
                title: "Immersive",
                systemImage: "rectangle.expand.vertical",
                isActive: presentation.mode == .immersive,
                compact: compact,
                accessibilityLabel: "Show Immersive",
                control: .immersive,
                action: { presentation.toggleImmersive() }
            )
            modeSegmentButton(
                title: "Lyrics",
                systemImage: "quote.bubble",
                isActive: presentation.mode == .lyrics,
                compact: compact,
                accessibilityLabel: "Lyrics",
                control: .lyrics,
                action: { presentation.toggleLyrics() }
            )
        }
        .padding(3)
        .background(
            ZStack {
                Capsule(style: .continuous).fill(.ultraThinMaterial)
                Capsule(style: .continuous).fill(Color.black.opacity(0.42))
            }
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
        )
    }

    private func modeSegmentButton(
        title: String,
        systemImage: String,
        isActive: Bool,
        compact: Bool,
        accessibilityLabel: String,
        control: PlayerControl,
        action: @escaping () -> Void
    ) -> some View {
        PlayerModeSegmentButton(
            title: title,
            systemImage: systemImage,
            isActive: isActive,
            compact: compact,
            accessibilityLabel: accessibilityLabel,
            action: action,
            onFocusChange: { updateAuxiliaryFocus(control, focused: $0) }
        )
    }

    // MARK: - Synthetic Preview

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
                HStack(spacing: 8) {
                    Color.clear.frame(width: 64, height: 1)
                    Label("Preview — not Now Playing", systemImage: "sparkles")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 30)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.75))
                        .accessibilityIdentifier("player.syntheticPreviewNotice")
                    Spacer()
                    Button("Close Preview", action: stopPreview)
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.plain)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 30)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.75))
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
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

    // MARK: - Card Mode

    private func card(frame: VisualizerFrameState) -> some View {
        let artSize = cardArtworkSize(for: frame)
        let isWide = frame.viewport.width >= 520

        return ZStack {
            oledBaseColor.ignoresSafeArea()

            // Pre-blurred cached artwork backdrop with calibrated dark contrast scrims
            if let blurredBackdrop = ArtworkImageCache.blurredBackdrop(for: frame.playback.track) {
                Image(nsImage: blurredBackdrop)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: max(1, frame.viewport.width), height: max(1, frame.viewport.height))
                    .opacity(0.42)
                    .scaleEffect(1.18)
                    .clipped()
                    .allowsHitTesting(false)
            } else {
                RadialGradient(
                    colors: [
                        frame.resolvedArtworkPalette.primary.swiftUIColor.opacity(0.32),
                        frame.resolvedArtworkPalette.secondary.swiftUIColor.opacity(0.14),
                        oledBaseColor
                    ],
                    center: .top,
                    startRadius: 20,
                    endRadius: max(frame.viewport.width, frame.viewport.height) * 0.85
                )
                .ignoresSafeArea()
            }

            LinearGradient(
                colors: [
                    Color.black.opacity(0.48),
                    Color.black.opacity(0.38),
                    Color.black.opacity(0.78),
                    oledBaseColor.opacity(0.94)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topChromeBar(isWide: isWide)

                Spacer(minLength: 10)

                // Hero Album Artwork
                PlayerArtwork(track: frame.playback.track, palette: frame.palette, contentMode: .fill)
                    .frame(width: artSize, height: artSize)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
                    }
                    .shadow(color: .black.opacity(0.5), radius: 28, y: 14)
                    .shadow(color: frame.resolvedArtworkPalette.primary.swiftUIColor.opacity(0.28), radius: 36, y: 12)

                Spacer(minLength: 14)

                // Title / Artist / Album Hierarchy
                VStack(spacing: 4) {
                    Text(frame.playback.track?.title ?? "Nothing Playing")
                        .font(.system(size: isWide ? 22 : 19, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .help(frame.playback.track?.title ?? "")
                    Text(trackSubtitle(for: frame.playback.track))
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                        .lineLimit(1)
                        .help(trackSubtitle(for: frame.playback.track))
                }
                .frame(maxWidth: min(460, frame.viewport.width - 40))
                .padding(.horizontal, 20)

                // Reserved-height frosted active lyric strip (zero layout shift)
                lyricCaptionStrip(frame: frame)
                    .padding(.top, 10)
                    .padding(.horizontal, 20)

                if !model.importLyricsStatus.isEmpty {
                    Label(model.importLyricsStatus, systemImage: "checkmark.circle.fill")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.1), in: Capsule())
                        .lineLimit(1)
                        .padding(.top, 6)
                }

                // Scrubber + Hero Transport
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
                .frame(maxWidth: min(420, frame.viewport.width - 28))
                .padding(.horizontal, 14)
                .padding(.top, 8)

                Spacer(minLength: 10)

                // Compact Bottom Utility Dock
                bottomUtilityDock
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
        }
        .foregroundStyle(.white)
    }

    private func lyricCaptionStrip(frame: VisualizerFrameState) -> some View {
        let caption = activeCaption(in: frame)
        let romanized: String? = (model.settings.showRomanization && caption != nil)
            ? caption.flatMap { LyricRomanizer.romanize($0) }
            : nil

        return ZStack {
            if let caption {
                VStack(spacing: 2) {
                    Text(caption)
                        .font(.system(size: 13.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                    if let romanized {
                        Text(romanized)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.62))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(.white.opacity(0.08), in: Capsule(style: .continuous))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 0.75)
                )
                .transition(.opacity)
            }
        }
        .frame(height: model.settings.showRomanization ? 48 : 34)
        .frame(maxWidth: min(460, frame.viewport.width - 40))
    }

    private var bottomUtilityDock: some View {
        HStack(spacing: 8) {
            Button {
                model.presentQuickSwitcher()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .semibold))
                    Text(model.settings.selectedTheme.displayName)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                }
                .foregroundStyle(.white.opacity(0.88))
                .padding(.horizontal, 12)
                .frame(minHeight: 30)
                .background(.white.opacity(0.08), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .help("Switch style or scene profile (⌘K)")
            .accessibilityLabel("Active style: \(model.settings.selectedTheme.displayName). Open Quick Switcher")

            Spacer(minLength: 8)

            Button {
                model.toggleDedicatedDisplay()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: model.lifecycle == .menuBarIdle ? "display" : "display.slash")
                        .font(.system(size: 11, weight: .semibold))
                    Text(model.lifecycle == .menuBarIdle ? "Display" : "Hide")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(model.lifecycle == .menuBarIdle ? .white.opacity(0.88) : Color.accentColor)
                .padding(.horizontal, 12)
                .frame(minHeight: 30)
                .background(
                    Capsule()
                        .fill(model.lifecycle == .menuBarIdle ? .white.opacity(0.08) : Color.accentColor.opacity(0.2))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(model.lifecycle == .menuBarIdle ? .white.opacity(0.12) : Color.accentColor.opacity(0.4), lineWidth: 0.75)
                )
            }
            .buttonStyle(.plain)
            .help(model.lifecycle == .menuBarIdle ? "Launch Dedicated Display" : "Hide Dedicated Display")
            .accessibilityLabel(model.lifecycle == .menuBarIdle ? "Launch Dedicated Display" : "Hide Dedicated Display")
        }
    }

    // MARK: - Immersive Mode

    private func immersive(frame: VisualizerFrameState) -> some View {
        let isWide = frame.viewport.width >= 520
        let caption = activeCaption(in: frame)
        let romanized: String? = (model.settings.showRomanization && caption != nil)
            ? caption.flatMap { LyricRomanizer.romanize($0) }
            : nil

        return ZStack {
            oledBaseColor.ignoresSafeArea()

            PlayerArtwork(track: frame.playback.track, palette: frame.palette, contentMode: .fill)
                .frame(width: max(1, frame.viewport.width), height: max(1, frame.viewport.height))
                .scaleEffect(breathing && allowsMotion ? 1.022 : 1)
                .animation(
                    allowsMotion ? .easeInOut(duration: model.breathingCycleDuration).repeatForever(autoreverses: true) : nil,
                    value: breathing
                )
                .clipped()
                .ignoresSafeArea()

            // Strong calibrated scrims guarantee text legibility even on pure-white covers
            LinearGradient(
                colors: [
                    Color.black.opacity(0.76),
                    Color.black.opacity(0.28),
                    Color.black.opacity(0.46),
                    Color.black.opacity(0.90)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [.clear, .black.opacity(0.45)],
                center: .center,
                startRadius: 80,
                endRadius: max(frame.viewport.width, frame.viewport.height) * 0.72
            )
            .ignoresSafeArea()

            VStack(spacing: 4) {
                Text(frame.playback.track?.title ?? "Nothing Playing")
                    .font(.system(size: isWide ? 24 : 20, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(trackSubtitle(for: frame.playback.track))
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
            }
            .padding(.horizontal, 28)
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, immersiveControls.isVisible ? 56 : 36)

            if immersiveControls.isVisible {
                topChromeBar(isWide: isWide)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .transition(.opacity.combined(with: .move(edge: .top)))

                VStack(spacing: 12) {
                    if let caption {
                        VStack(spacing: 3) {
                            Text(caption)
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                            if let romanized {
                                Text(romanized)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.white.opacity(0.72))
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
                        )
                        .padding(.horizontal, 12)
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
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        ZStack {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(.ultraThinMaterial)
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Color.black.opacity(0.54))
                        }
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(.white.opacity(0.18), lineWidth: 0.75)
                    }
                    .shadow(color: .black.opacity(0.4), radius: 22, y: 10)
                    .frame(maxWidth: min(440, frame.viewport.width - 32))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 22)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .foregroundStyle(.white)
    }

    // MARK: - Lyrics Mode

    private func lyrics(frame: VisualizerFrameState) -> some View {
        ZStack {
            if lyricsDisplayStyle == .karaoke {
                UniversalBackgroundView(state: frame, isActive: isPlayerActive)
                    .ignoresSafeArea()
                KaraokeLyricsSheetView(
                    state: frame,
                    onSeek: { position in
                        model.transportActions().seek(position)
                    }
                )
            } else {
                PlayerLyricsStage(model: model, state: frame, isActive: isPlayerActive)
            }

            VStack {
                HStack(spacing: 8) {
                    Color.clear.frame(width: 68, height: 1)
                        .allowsHitTesting(false)
                    HStack(spacing: 2) {
                        lyricsStylePillButton(title: "Visual", style: .visual)
                        lyricsStylePillButton(title: "Karaoke", style: .karaoke)
                    }
                    .padding(3)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.75))

                    Spacer()

                    HStack(spacing: 6) {
                        PlayerIconCircleButton(
                            systemImage: "square.and.arrow.up",
                            accessibilityLabel: "Export Lyric Card",
                            tooltip: "Export Lyric Card (⌘⇧S)",
                            action: { model.presentLyricCardExporter() }
                        )
                        PlayerIconCircleButton(
                            systemImage: "magnifyingglass",
                            accessibilityLabel: "Quick Switcher",
                            tooltip: "Quick Switcher (⌘K)",
                            action: { model.presentQuickSwitcher() }
                        )
                        PlayerIconCircleButton(
                            systemImage: "slider.horizontal.3",
                            accessibilityLabel: "Visual Settings",
                            tooltip: "Visual Settings",
                            action: { model.presentGlowSettings() }
                        )
                        Button {
                            presentation.toggleLyrics()
                        } label: {
                            Label("Close Lyrics", systemImage: "xmark")
                                .font(.system(size: 12, weight: .semibold))
                                .labelStyle(.titleAndIcon)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 32)
                                .background(.ultraThinMaterial, in: Capsule())
                                .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.75))
                        }
                        .buttonStyle(.plain)
                        .help("Return to Player Card")
                        .accessibilityLabel("Close Lyrics")
                    }
                }
                .padding(.top, 10)
                .padding(.horizontal, 14)

                Spacer()

                lyricsSyncAndToolsBar
                    .padding(.bottom, 12)
            }
        }
    }

    private func lyricsStylePillButton(title: String, style: LyricsDisplayStyle) -> some View {
        let isSelected = lyricsDisplayStyle == style
        return Button(title) {
            lyricsDisplayStyle = style
        }
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(isSelected ? .white : .white.opacity(0.68))
        .padding(.horizontal, 10)
        .frame(minHeight: 24)
        .background(Capsule().fill(isSelected ? .white.opacity(0.22) : .clear))
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) lyrics mode")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var lyricsSyncAndToolsBar: some View {
        HStack(spacing: 6) {
            Button("-50ms") {
                model.adjustLyricTimingOffset(by: -CachedTrackData.timingOffsetStep)
            }
            .help("Shift lyrics earlier ([)")
            .accessibilityLabel("Shift lyrics earlier 50 milliseconds")

            Button(formattedLyricOffset(model.currentLyricTimingOffset)) {
                model.resetLyricTimingOffset()
            }
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .monospacedDigit()
            .help("Reset lyric sync offset (\\)")
            .accessibilityLabel("Lyric sync offset \(formattedLyricOffset(model.currentLyricTimingOffset)). Click to reset.")

            Button("+50ms") {
                model.adjustLyricTimingOffset(by: CachedTrackData.timingOffsetStep)
            }
            .help("Shift lyrics later (])")
            .accessibilityLabel("Shift lyrics later 50 milliseconds")

            Divider().frame(height: 12).overlay(.white.opacity(0.22))

            Button("Versions") {
                model.presentLyricsVersionPicker()
            }
            .help("Switch LRCLIB lyrics version")

            Button("Tap-Sync") {
                model.presentTapToTimeEditor()
            }
            .help("Tap-to-time lyrics creator")

            Button("Card") {
                model.presentLyricCardExporter()
            }
            .help("Export shareable lyric card (⌘⇧S)")

            Button {
                _ = model.bookmarkCurrentLyricLine()
            } label: {
                Image(systemName: model.bookmarkFeedback.isEmpty ? "bookmark" : "bookmark.fill")
                    .foregroundStyle(model.bookmarkFeedback.isEmpty ? .white.opacity(0.85) : Color.accentColor)
            }
            .disabled(model.playback.track == nil)
            .help("Bookmark current lyric line (⌘B)")
            .accessibilityLabel("Bookmark current lyric line")

            Button {
                if model.isCurrentTrackThemePinned {
                    model.unpinCurrentTrackTheme()
                } else {
                    model.pinCurrentThemeForTrack()
                }
            } label: {
                Image(systemName: model.isCurrentTrackThemePinned ? "pin.fill" : "pin")
                    .foregroundStyle(model.isCurrentTrackThemePinned ? Color.accentColor : .white.opacity(0.85))
            }
            .disabled(model.playback.track == nil)
            .help(model.isCurrentTrackThemePinned ? "Unpin theme for this track" : "Pin current theme for this track")
            .accessibilityLabel(model.isCurrentTrackThemePinned ? "Unpin track theme" : "Pin track theme")
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(.white.opacity(0.88))
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            ZStack {
                Capsule(style: .continuous).fill(.ultraThinMaterial)
                Capsule(style: .continuous).fill(Color.black.opacity(0.45))
            }
        )
        .overlay(Capsule(style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.75))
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
                Button("Switch Lyrics Version…") { model.presentLyricsVersionPicker() }
                Button("Tap-to-Time Sync…") { model.presentTapToTimeEditor() }
                Button("Import Lyrics (.lrc/.ttml)…") { presentLyricsImportPanel(for: model) }
                Button("Bookmark Current Line (⌘B)") { _ = model.bookmarkCurrentLyricLine() }
                Button("Saved Lines & History…") { model.presentLyricJournal() }
                Button("Export Lyric Card… (⌘⇧S)") { model.presentLyricCardExporter() }
            }
            Menu("Sleep Timer (\(model.sleepTimerMode.displayName))") {
                Button("Off") { model.startSleepTimer(.off) }
                Divider()
                ForEach([15, 30, 45, 60], id: \.self) { mins in
                    Button("\(mins) min") { model.startSleepTimer(.minutes(mins)) }
                }
                Button("End of Track") { model.startSleepTimer(.endOfTrack) }
                if let remaining = model.sleepTimerRemainingSeconds {
                    Divider()
                    Text("Remaining: \(SleepTimerPolicy.formattedRemaining(remaining))")
                }
            }
            Toggle("Live Desktop Wallpaper", isOn: Binding(
                get: { model.settings.desktopWallpaper.isEnabled },
                set: { model.settings.desktopWallpaper.isEnabled = $0 }
            ))
            Toggle("Auto-Cycle Theme Deck", isOn: Binding(
                get: { model.settings.themeRotation.isEnabled },
                set: { model.settings.themeRotation.isEnabled = $0 }
            ))
            Toggle("Romanized Subtitles", isOn: Binding(
                get: { model.settings.showRomanization },
                set: { model.settings.showRomanization = $0 }
            ))
            Toggle("Live Lyric Translation", isOn: Binding(
                get: { model.settings.showLyricTranslation },
                set: { model.settings.showLyricTranslation = $0 }
            ))
            Toggle("Floating Lyrics Overlay", isOn: Binding(
                get: { model.settings.floatingLyrics.isEnabled },
                set: { model.settings.floatingLyrics.isEnabled = $0 }
            ))
            Toggle("Compact Mini-Player Pill", isOn: Binding(
                get: { model.settings.miniPlayer.isEnabled },
                set: { model.settings.miniPlayer.isEnabled = $0 }
            ))
            Toggle("Float Window on Top", isOn: Binding(
                get: { model.settings.miniPlayer.floatPlayerWindowOnTop },
                set: { model.settings.miniPlayer.floatPlayerWindowOnTop = $0 }
            ))
            Button(model.isCurrentTrackThemePinned ? "Unpin Theme for Track" : "Pin Theme for Track") {
                if model.isCurrentTrackThemePinned {
                    model.unpinCurrentTrackTheme()
                } else {
                    model.pinCurrentThemeForTrack()
                }
            }
            .disabled(model.playback.track == nil)
            Toggle("Diagnostics HUD", isOn: Binding(
                get: { model.settings.showDiagnosticsHUD },
                set: { model.settings.showDiagnosticsHUD = $0 }
            ))
            Divider()
            Menu("Theme") {
                ForEach(PresentationCatalog.availableSections, id: \.id) { section in
                    Section(section.title) {
                        ForEach(section.themes, id: \.self) { theme in
                            Button {
                                model.settings.selectedTheme = theme
                            } label: {
                                if model.settings.selectedTheme == theme {
                                    Label(theme.displayName, systemImage: "checkmark")
                                } else {
                                    Text(theme.displayName)
                                }
                            }
                        }
                    }
                }
            }
            Menu("Display") {
                ForEach(DisplayMode.allCases, id: \.self) { mode in
                    Button {
                        model.selectDisplayMode(mode)
                    } label: {
                        if model.settings.displayMode == mode {
                            Label(displayTitle(mode), systemImage: "checkmark")
                        } else {
                            Text(displayTitle(mode))
                        }
                    }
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
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.88))
                .frame(width: 36, height: 36)
                .background(.white.opacity(0.08), in: Circle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("More playback and lyric options")
        .accessibilityLabel("Options")
    }

    private func trackSubtitle(for track: TrackMetadata?) -> String {
        guard let track else { return "Play something in Apple Music" }
        let artist = track.artist.trimmingCharacters(in: .whitespacesAndNewlines)
        let album = track.album.trimmingCharacters(in: .whitespacesAndNewlines)
        if !artist.isEmpty && !album.isEmpty { return "\(artist) — \(album)" }
        return !artist.isEmpty ? artist : (!album.isEmpty ? album : "Apple Music")
    }

    private func activeCaption(in frame: VisualizerFrameState) -> String? {
        guard let lyrics = frame.lyrics,
              lyrics.quality != .unsynced,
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
        let byWidth = frame.viewport.width * 0.62
        let byHeight = frame.viewport.height * 0.38
        return min(320, max(150, min(byWidth, byHeight)))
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

// MARK: - Supporting Controls & Helpers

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

private enum LyricsDisplayStyle: String, CaseIterable, Hashable {
    case visual
    case karaoke
}

enum PlayerTransportControl: Hashable {
    case favorite, previous, playPause, next, options, scrubber
}

private struct PlayerModeSegmentButton: View {
    let title: String
    let systemImage: String
    let isActive: Bool
    let compact: Bool
    let accessibilityLabel: String
    let action: () -> Void
    let onFocusChange: (Bool) -> Void
    @State private var isHovered = false
    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                if !compact || isActive {
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(isActive ? .white : .white.opacity(isHovered ? 0.92 : 0.68))
            .padding(.horizontal, compact && !isActive ? 9 : 11)
            .frame(minHeight: 26)
            .background(
                Capsule(style: .continuous)
                    .fill(isActive ? .white.opacity(0.22) : (isHovered ? .white.opacity(0.08) : .clear))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
        .onHover { isHovered = $0 }
        .focusable()
        .focused($focused)
        .onChange(of: focused) { _, value in onFocusChange(value) }
    }
}

private struct PlayerIconCircleButton: View {
    let systemImage: String
    let accessibilityLabel: String
    let tooltip: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.white.opacity(isHovered ? 1 : 0.85))
                .frame(width: 30, height: 30)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(isHovered ? 0.24 : 0.14), lineWidth: 0.75))
        }
        .buttonStyle(.plain)
        .help(tooltip)
        .accessibilityLabel(accessibilityLabel)
        .onHover { isHovered = $0 }
    }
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
        VStack(spacing: 12) {
            if model.playback.duration > 0 {
                PlayerScrubber(
                    position: scrubbing.position ?? model.playback.position,
                    duration: model.playback.duration,
                    isFocused: focusedControl == .scrubber,
                    onScrubChanged: { newValue in
                        scrubbing.update(newValue)
                        onInteraction()
                    },
                    onScrubEnded: {
                        completeScrubbing(&scrubbing, using: model.transportActions().seek)
                        onInteraction()
                    },
                    onStep: { delta in
                        let current = scrubbing.position ?? model.playback.position
                        let clamped = min(model.playback.duration, max(0, current + delta))
                        model.transportActions().seek(clamped)
                        scrubbing.reset()
                        onInteraction()
                    }
                )
                .focusable()
                .focused($focusedControl, equals: .scrubber)
            }

            HStack(spacing: 14) {
                PlayerFavoriteButton(model: model)
                    .focusable()
                    .focused($focusedControl, equals: .favorite)
                    .onKeyPress { key in
                        guard key.key == .space else { return .ignored }
                        guard model.playback.track != nil, !model.isFavoriteWritePending else { return .handled }
                        model.transportActions().toggleFavorite()
                        return .handled
                    }

                Button(action: model.transportActions().previous) {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .buttonStyle(PlayerSecondaryTransportButtonStyle())
                .help("Previous track")
                .accessibilityLabel("Previous track")
                .focusable()
                .focused($focusedControl, equals: .previous)
                .onKeyPress { key in
                    guard key.key == .leftArrow else { return .ignored }
                    model.transportActions().previous()
                    return .handled
                }

                Button(action: model.transportActions().playPause) {
                    Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.black)
                        .offset(x: model.isPlaying ? 0 : 1.5)
                }
                .buttonStyle(PlayerPrimaryPlayButtonStyle())
                .help(model.isPlaying ? "Pause" : "Play")
                .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
                .focusable()
                .focused($focusedControl, equals: .playPause)

                Button(action: model.transportActions().next) {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .buttonStyle(PlayerSecondaryTransportButtonStyle())
                .help("Next track")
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
            .frame(minHeight: 52)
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

private struct PlayerScrubber: View {
    let position: TimeInterval
    let duration: TimeInterval
    let isFocused: Bool
    let onScrubChanged: (TimeInterval) -> Void
    let onScrubEnded: () -> Void
    let onStep: (TimeInterval) -> Void

    @State private var isHovered = false
    @State private var isDragging = false

    private var safeDuration: TimeInterval { max(1, duration) }
    private var fraction: CGFloat {
        CGFloat(min(1, max(0, position / safeDuration)))
    }
    private var isEmphasized: Bool { isHovered || isDragging || isFocused }

    var body: some View {
        VStack(spacing: 5) {
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let trackHeight: CGFloat = isEmphasized ? 6 : 4
                let thumbSize: CGFloat = isEmphasized ? 12 : 0
                let clampedX = width * fraction

                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(.white.opacity(0.2))
                        .frame(height: trackHeight)
                    Capsule(style: .continuous)
                        .fill(.white.opacity(isEmphasized ? 1.0 : 0.88))
                        .frame(width: max(0, clampedX), height: trackHeight)
                    if thumbSize > 0 {
                        Circle()
                            .fill(.white)
                            .frame(width: thumbSize, height: thumbSize)
                            .shadow(color: .black.opacity(0.45), radius: 4, y: 1)
                            .offset(x: min(max(0, clampedX - thumbSize * 0.5), width - thumbSize))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            let ratio = min(1, max(0, value.location.x / width))
                            onScrubChanged(TimeInterval(ratio) * safeDuration)
                        }
                        .onEnded { _ in
                            isDragging = false
                            onScrubEnded()
                        }
                )
            }
            .frame(height: 18)
            .onHover { isHovered = $0 }
            .animation(.easeOut(duration: 0.14), value: isEmphasized)

            HStack {
                Text(formatPlaybackTime(position))
                Spacer()
                Text(formatPlaybackTime(duration))
            }
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.66))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(formatPlaybackTime(position)) of \(formatPlaybackTime(duration))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onStep(5)
            case .decrement: onStep(-5)
            @unknown default: break
            }
        }
    }
}

struct PlayerFavoriteButton: View {
    let model: AppModel
    @State private var isHovered = false

    var body: some View {
        let isFav = model.playback.track?.isFavorited == true
        Button(action: model.transportActions().toggleFavorite) {
            Image(systemName: isFav ? "heart.fill" : "heart")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isFav ? Color.pink : .white.opacity(isHovered ? 1 : 0.78))
                .frame(width: 36, height: 36)
                .background(.white.opacity(isHovered ? 0.14 : 0.08), in: Circle())
        }
        .buttonStyle(.plain)
        .help(isFav ? "Remove from Favorites" : "Favorite track")
        .accessibilityLabel(isFav ? "Remove Favorite" : "Favorite")
        .accessibilityValue(isFav ? "On" : "Off")
        .disabled(model.playback.track == nil || model.isFavoriteWritePending)
        .opacity(model.playback.track == nil ? 0.4 : 1)
        .onHover { isHovered = $0 }
    }
}

struct PlayerLyricsButton: View {
    let action: () -> Void
    var onFocusChange: (Bool) -> Void = { _ in }
    @FocusState private var focused: Bool

    var body: some View {
        Button(action: action) {
            Label("Lyrics", systemImage: "quote.bubble")
                .font(.system(size: 12.5, weight: .semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: 34)
                .background(.white.opacity(0.12), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.75))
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

private struct PlayerPrimaryPlayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: 50, height: 50)
            .background(.white, in: Circle())
            .shadow(color: .black.opacity(0.32), radius: 10, y: 4)
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct PlayerSecondaryTransportButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(width: 40, height: 40)
            .background(.white.opacity(configuration.isPressed ? 0.2 : 0.08), in: Circle())
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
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
            ZStack {
                LinearGradient(
                    colors: [
                        palette.primary.swiftUIColor.opacity(0.65),
                        palette.secondary.swiftUIColor.opacity(0.8),
                        palette.deepBackground.swiftUIColor
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .strokeBorder(.white.opacity(0.14), lineWidth: 1)
                    .frame(width: 112, height: 112)
                Circle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 72, height: 72)
                Image(systemName: "music.note")
                    .font(.system(size: 38, weight: .light))
                    .foregroundStyle(.white.opacity(0.82))
            }
            .accessibilityLabel("Album artwork placeholder for \(track?.title ?? "current track")")
        }
    }
}
