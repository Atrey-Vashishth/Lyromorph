import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LyromorphCore
import LyromorphVisuals

@MainActor
func formattedLyricOffset(_ offset: TimeInterval) -> String {
    let ms = Int((offset * 1_000.0).rounded())
    if ms == 0 { return "0 ms" }
    return ms > 0 ? "+\(ms) ms" : "\(ms) ms"
}

@MainActor
func presentLyricsImportPanel(for model: AppModel) {
    let panel = NSOpenPanel()
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.canChooseFiles = true
    var types: [UTType] = []
    if let lrc = UTType(filenameExtension: "lrc") { types.append(lrc) }
    if let ttml = UTType(filenameExtension: "ttml") { types.append(ttml) }
    if !types.isEmpty {
        panel.allowedContentTypes = types
    }
    panel.prompt = "Import Lyrics"
    panel.title = "Import Local Lyrics (.lrc / .ttml)"
    if panel.runModal() == .OK, let url = panel.url {
        Task { @MainActor in
            await model.importLocalLyricsFromUI(url: url)
        }
    }
}

@MainActor
struct MenuBarActions {
    let model: AppModel
    private let openSettingsHandler: () -> Void
    private let openURLHandler: (URL) -> Void
    private let quitHandler: () -> Void

    init(
        model: AppModel,
        openSettings: @escaping () -> Void,
        openURL: @escaping (URL) -> Void = { NSWorkspace.shared.open($0) },
        quit: @escaping () -> Void = { NSApplication.shared.terminate(nil) }
    ) {
        self.model = model
        self.openSettingsHandler = openSettings
        self.openURLHandler = openURL
        self.quitHandler = quit
    }

    func openLyromorph() {
        model.presentControlWindow()
    }

    func selectTheme(_ theme: VisualizerThemeKind) {
        model.settings.selectedTheme = theme
    }

    func setKeepAwake(_ enabled: Bool) {
        model.settings.keepAwakeDuringPlayback = enabled
    }

    func setScreensaverPlayerEnabled(_ enabled: Bool) {
        model.settings.screensaverPlayerEnabled = enabled
    }

    func setNonLockscreenVisibility(_ enabled: Bool) {
        model.settings.nonLockscreenVisibility = enabled
    }

    func setDisplayEnabled(_ enabled: Bool, for displayID: String) {
        model.setDisplayEnabled(enabled, for: displayID)
    }

    func setDisplayMirrored(_ mirrored: Bool) {
        model.setDisplayMirrored(mirrored)
    }

    func setDisplayTheme(_ theme: VisualizerThemeKind, for displayID: String) {
        model.setDisplayTheme(theme, for: displayID)
    }

    func setDisplayBackground(_ mode: BackgroundMode, for displayID: String) {
        model.setDisplayBackground(mode, for: displayID)
    }

    func selectFont(_ font: LyricFontChoice) {
        model.settings.typography = TypographySettings(font: font, textScale: model.settings.typography.textScale)
    }

    func setTextScale(_ scale: Double) {
        model.settings.typography = TypographySettings(font: model.settings.typography.font, textScale: scale)
    }

    func resetTextScale() {
        VisualSettingsPanel.resetTextScale(in: &model.settings)
    }

    func setAutoSyncColors(_ enabled: Bool) {
        model.settings.autoSyncColors = enabled
    }

    func setLyricTextOverride(_ color: LyromorphCore.RGBColor) {
        model.settings.autoSyncColors = false
        model.settings.lyricTextOverride = color
    }

    func setHighlightOverride(_ color: LyromorphCore.RGBColor) {
        model.settings.autoSyncColors = false
        model.settings.highlightOverride = color
    }

    func setSecondaryTextOverride(_ color: LyromorphCore.RGBColor) {
        model.settings.autoSyncColors = false
        model.settings.secondaryTextOverride = color
    }

    func resetColors() {
        VisualSettingsPanel.resetColors(in: &model.settings)
    }

    func checkForUpdates() {
        model.presentUpdateCheck()
    }

    func showLicense() {
        model.presentLicense()
    }

    func openSettingsAction() {
        NSApp.activate(ignoringOtherApps: true)
        openSettingsHandler()
    }

    func openPermissionSetup() {
        model.presentOnboarding()
    }

    func reportBug() {
        openURLHandler(SupportContact.bugReportURL)
    }

    func quitApp() {
        quitHandler()
    }
}

struct MenuBarContentView: View {
    static let screensaverHelpText = "Lyromorph screensaver only; not the macOS login window."

    let model: AppModel
    @Environment(\.openSettings) private var openSettings

    private var actions: MenuBarActions {
        MenuBarActions(
            model: model,
            openSettings: { openSettings() }
        )
    }

    var body: some View {
        Group {
            nowPlayingHeader
            Divider()
            Button("Open Lyromorph") { actions.openLyromorph() }
            Button(model.lifecycle == .menuBarIdle ? "Launch Dedicated Display" : "Hide Dedicated Display") {
                model.toggleDedicatedDisplay()
            }
            Button("Activate Screensaver Now") { model.activateScreensaver() }
            Button("Quick Switcher…") { model.presentQuickSwitcher() }
                .keyboardShortcut("k", modifiers: .command)

            Divider()

            Menu("Overlays & Desktop") {
                Toggle("Floating Lyrics Overlay", isOn: Binding(
                    get: { model.settings.floatingLyrics.isEnabled },
                    set: { model.settings.floatingLyrics.isEnabled = $0 }
                ))
                Toggle("Click-Through Floating Lyrics", isOn: Binding(
                    get: { model.settings.floatingLyrics.clickThrough },
                    set: { model.settings.floatingLyrics.clickThrough = $0 }
                ))
                .disabled(!model.settings.floatingLyrics.isEnabled)
                Divider()
                Toggle("Compact Mini-Player Pill", isOn: Binding(
                    get: { model.settings.miniPlayer.isEnabled },
                    set: { model.settings.miniPlayer.isEnabled = $0 }
                ))
                Toggle("Float Player on Top", isOn: Binding(
                    get: { model.settings.miniPlayer.floatPlayerWindowOnTop },
                    set: { model.settings.miniPlayer.floatPlayerWindowOnTop = $0 }
                ))
                Divider()
                Toggle("Live Desktop Wallpaper", isOn: Binding(
                    get: { model.settings.desktopWallpaper.isEnabled },
                    set: { model.settings.desktopWallpaper.isEnabled = $0 }
                ))
                Toggle("Track-Change Toast", isOn: Binding(
                    get: { model.settings.notificationToast.isEnabled },
                    set: { model.settings.notificationToast.isEnabled = $0 }
                ))
                Toggle("Menu-Bar Lyric Ticker", isOn: Binding(
                    get: { model.settings.showMenuBarLyricTicker },
                    set: { model.settings.showMenuBarLyricTicker = $0 }
                ))
                Toggle("Menu-Bar Live Waveform", isOn: Binding(
                    get: { model.settings.notificationToast.showMenuBarWaveform },
                    set: { model.settings.notificationToast.showMenuBarWaveform = $0 }
                ))
            }

            Menu("Lyrics & Journal") {
                Text("Offset: \(formattedLyricOffset(model.currentLyricTimingOffset))")
                Button("Earlier (-50 ms)") { model.adjustLyricTimingOffset(by: -CachedTrackData.timingOffsetStep) }
                Button("Later (+50 ms)") { model.adjustLyricTimingOffset(by: CachedTrackData.timingOffsetStep) }
                Button("Reset Offset") { model.resetLyricTimingOffset() }
                Divider()
                Button("Switch Lyrics Version…") { model.presentLyricsVersionPicker() }
                Button("Tap-to-Time Lyrics…") { model.presentTapToTimeEditor() }
                Button("Import Lyrics (.lrc/.ttml)…") { presentLyricsImportPanel(for: model) }
                Divider()
                Button("Bookmark Current Line") { _ = model.bookmarkCurrentLyricLine() }
                    .disabled(model.playback.track == nil)
                Button("Saved Lines & History…") { model.presentLyricJournal() }
                Button("Export Lyric Card…") { model.presentLyricCardExporter() }
                Divider()
                Toggle("Romanized Subtitles", isOn: Binding(
                    get: { model.settings.showRomanization },
                    set: { model.settings.showRomanization = $0 }
                ))
                Toggle("Live Lyric Translation", isOn: Binding(
                    get: { model.settings.showLyricTranslation },
                    set: { model.settings.showLyricTranslation = $0 }
                ))
            }

            Menu(sleepTimerMenuTitle) {
                Button("Off") { model.startSleepTimer(.off) }
                Divider()
                ForEach([15, 30, 45, 60], id: \.self) { mins in
                    Button {
                        model.startSleepTimer(.minutes(mins))
                    } label: {
                        if model.sleepTimerMode == .minutes(mins) {
                            Label("\(mins) min", systemImage: "checkmark")
                        } else {
                            Text("\(mins) min")
                        }
                    }
                }
                Button {
                    model.startSleepTimer(.endOfTrack)
                } label: {
                    if model.sleepTimerMode == .endOfTrack {
                        Label("End of Track", systemImage: "checkmark")
                    } else {
                        Text("End of Track")
                    }
                }
            }

            Divider()

            Menu("Scene Profiles") {
                ForEach(model.allSceneProfiles) { profile in
                    Button(profile.name) { model.applySceneProfile(profile) }
                }
                Divider()
                Button("Save Current Scene") {
                    let count = model.settings.customSceneProfiles.count + 1
                    model.saveCurrentAsSceneProfile(name: "Scene \(count)")
                }
            }

            Menu("Style") {
                ForEach(PresentationCatalog.availableSections, id: \.id) { section in
                    Section(section.title) {
                        ForEach(section.themes, id: \.self) { theme in
                            Button {
                                actions.selectTheme(theme)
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

            Menu("Displays") {
                let connected = model.displays.connectedDisplays()
                let labels = DisplayLabeler.labels(for: connected)
                let config = model.resolvedDisplayConfiguration()
                Menu("Display Mode") {
                    ForEach(DisplayMode.allCases, id: \.self) { mode in
                        Button {
                            model.selectDisplayMode(mode)
                        } label: {
                            if model.settings.displayMode == mode {
                                Label(displayModeTitle(mode), systemImage: "checkmark")
                            } else {
                                Text(displayModeTitle(mode))
                            }
                        }
                    }
                }
                Toggle("Mirror Content", isOn: Binding(
                    get: { config.mirrored },
                    set: { actions.setDisplayMirrored($0) }
                ))
                Divider()
                ForEach(connected, id: \.id) { display in
                    let isEnabled = config.isEnabled(for: display.id, defaultEnabled: display.isMain)
                    let assigned = config.mirrored
                        ? config.mirroredAssignment
                        : (config.independentAssignments[display.id] ?? DisplayAssignment(
                            displayID: display.id,
                            isEnabled: isEnabled,
                            theme: model.settings.selectedTheme,
                            backgroundMode: model.settings.backgroundMode
                        ))
                    Menu(labels[display.id] ?? display.name) {
                        Toggle("Show on Display", isOn: Binding(
                            get: { isEnabled },
                            set: { actions.setDisplayEnabled($0, for: display.id) }
                        ))
                        Divider()
                        Menu("Style") {
                            ForEach(PresentationCatalog.availableSections, id: \.id) { section in
                                Section(section.title) {
                                    ForEach(section.themes, id: \.self) { theme in
                                        Button {
                                            actions.setDisplayTheme(theme, for: display.id)
                                        } label: {
                                            if assigned.theme == theme {
                                                Label(theme.displayName, systemImage: "checkmark")
                                            } else {
                                                Text(theme.displayName)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Menu("Background") {
                            ForEach(BackgroundMode.allCases, id: \.self) { mode in
                                Button {
                                    actions.setDisplayBackground(mode, for: display.id)
                                } label: {
                                    if assigned.backgroundMode == mode {
                                        Label(mode.displayName, systemImage: "checkmark")
                                    } else {
                                        Text(mode.displayName)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Menu("Playback & Appearance") {
                Menu("Playback Source") {
                    ForEach(PlaybackSourcePreference.allCases, id: \.self) { source in
                        Button {
                            model.settings.playbackSource = source
                        } label: {
                            if model.settings.playbackSource == source {
                                Label(source.displayName, systemImage: "checkmark")
                            } else {
                                Text(source.displayName)
                            }
                        }
                    }
                }
                Toggle("Smart Auto-Theme by Energy", isOn: Binding(
                    get: { model.settings.autoThemeByEnergy },
                    set: { model.settings.autoThemeByEnergy = $0 }
                ))
                Toggle("Theme Rotation Deck", isOn: Binding(
                    get: { model.settings.themeRotation.isEnabled },
                    set: { model.settings.themeRotation.isEnabled = $0 }
                ))
                Divider()
                Toggle("Keep Screen Awake", isOn: Binding(
                    get: { model.settings.keepAwakeDuringPlayback },
                    set: { actions.setKeepAwake($0) }
                ))
                Toggle("Lock Screen Player", isOn: Binding(
                    get: { model.settings.screensaverPlayerEnabled },
                    set: { actions.setScreensaverPlayerEnabled($0) }
                ))
                Toggle("Non-Lockscreen Visibility", isOn: Binding(
                    get: { model.settings.nonLockscreenVisibility },
                    set: { actions.setNonLockscreenVisibility($0) }
                ))
                Toggle("Diagnostics HUD", isOn: Binding(
                    get: { model.settings.showDiagnosticsHUD },
                    set: { model.settings.showDiagnosticsHUD = $0 }
                ))
                Divider()
                Menu("Font") {
                    ForEach(LyricFontChoice.allCases, id: \.self) { choice in
                        Button {
                            actions.selectFont(choice)
                        } label: {
                            if model.settings.typography.font == choice {
                                Label(choice.displayName, systemImage: "checkmark")
                            } else {
                                Text(choice.displayName)
                            }
                        }
                    }
                }
                Menu("Text Size") {
                    ForEach(Self.textScaleSteps, id: \.self) { scale in
                        Button {
                            actions.setTextScale(scale)
                        } label: {
                            let label = "\(Int((scale * 100).rounded()))%"
                            if abs(model.settings.typography.textScale - scale) < 0.01 {
                                Label(label, systemImage: "checkmark")
                            } else {
                                Text(label)
                            }
                        }
                    }
                    Divider()
                    Button("Reset Text Size") { actions.resetTextScale() }
                }
                Menu("Colors") {
                    Toggle("Auto Sync", isOn: Binding(
                        get: { model.settings.autoSyncColors },
                        set: { actions.setAutoSyncColors($0) }
                    ))
                    Divider()
                    Menu("Lyric Text") {
                        ForEach(Self.colorPresets, id: \.name) { preset in
                            Button(preset.name) { actions.setLyricTextOverride(preset.color) }
                        }
                    }
                    Menu("Highlight") {
                        ForEach(Self.colorPresets, id: \.name) { preset in
                            Button(preset.name) { actions.setHighlightOverride(preset.color) }
                        }
                    }
                    Menu("Secondary Text") {
                        ForEach(Self.colorPresets, id: \.name) { preset in
                            Button(preset.name) { actions.setSecondaryTextOverride(preset.color) }
                        }
                    }
                    Divider()
                    Button("Open Color Wheel…") { model.presentGlowSettings() }
                    Button("Reset Colors") { actions.resetColors() }
                }
            }

            Divider()

            Button("Visual Settings…") { model.presentGlowSettings() }
            Button("Settings…") { actions.openSettingsAction() }
                .keyboardShortcut(",", modifiers: .command)
            Menu("Help & App") {
                Button("Permission Setup…") { actions.openPermissionSetup() }
                Button("Check for Updates…") { actions.checkForUpdates() }
                Button("License…") { actions.showLicense() }
                Button("Report a Bug") { actions.reportBug() }
            }
            Divider()
            Button("Quit Lyromorph") { actions.quitApp() }
                .keyboardShortcut("q", modifiers: .command)
        }
    }

    @ViewBuilder
    private var nowPlayingHeader: some View {
        if let track = model.playback.track {
            Text("\(track.title) — \(track.artist)")
            Button(model.playback.isPlaying ? "Pause" : "Play", action: model.transportActions().playPause)
            Button("Previous Track", action: model.transportActions().previous)
            Button("Next Track", action: model.transportActions().next)
        } else {
            Text("Play something in Apple Music or Spotify")
        }
    }

    private var sleepTimerMenuTitle: String {
        if let remaining = model.sleepTimerRemainingSeconds {
            return "Sleep Timer (\(SleepTimerPolicy.formattedRemaining(remaining)))"
        }
        return model.sleepTimerMode == .endOfTrack ? "Sleep Timer (End of Track)" : "Sleep Timer"
    }

    private func displayModeTitle(_ mode: DisplayMode) -> String {
        switch mode {
        case .single: "Single"
        case .mirrored: "Mirror"
        case .split: "Split"
        }
    }

    private static let textScaleSteps: [Double] = [0.75, 0.9, 1.0, 1.15, 1.3, 1.5]

    private static let colorPresets: [(name: String, color: LyromorphCore.RGBColor)] = [
        ("White", LyromorphCore.RGBColor(red: 1, green: 1, blue: 1)),
        ("Cyan", LyromorphCore.RGBColor(red: 0.2, green: 0.85, blue: 0.95)),
        ("Coral", LyromorphCore.RGBColor(red: 1, green: 0.42, blue: 0.32)),
        ("Violet", LyromorphCore.RGBColor(red: 0.68, green: 0.35, blue: 1)),
        ("Gold", LyromorphCore.RGBColor(red: 1, green: 0.82, blue: 0.25))
    ]
}
