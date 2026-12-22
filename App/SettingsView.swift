import Carbon
import SwiftUI
import LyromorphCore
import LyromorphVisuals
import LyromorphLyrics

struct SettingsView: View {
    let model: AppModel
    @State private var selectedTab: SettingsTab = .general
    @State private var mediaUserToken = ""
    @State private var mediaTokenDirty = false
    @State private var llmAPIKey = ""
    @State private var llmKeyDirty = false
    @State private var llmBaseURL = "http://localhost:11434"
    @State private var newSceneProfileName = ""

    var body: some View {
        TabView(selection: $selectedTab) {
            general
                .tabItem { Label("General", systemImage: "slider.horizontal.3") }
                .tag(SettingsTab.general)
            VisualSettingsPanel(
                settings: Binding(
                    get: { model.settings },
                    set: { model.settings = $0 }
                ),
                onTestLyrics: {
                    Task { @MainActor in
                        model.requestTestLyricsPreview()
                    }
                },
                onAdvancedSettings: {
                    Task { @MainActor in
                        selectedTab = .advanced
                    }
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .tabItem { Label("Visuals", systemImage: "sparkles") }
            .tag(SettingsTab.visuals)
            displays
                .tabItem { Label("Displays", systemImage: "display.2") }
                .tag(SettingsTab.displays)
            advanced
                .tabItem { Label("Advanced", systemImage: "key") }
                .tag(SettingsTab.advanced)
        }
        .padding(18)
        .frame(width: 680, height: 580)
        .task {
            if let storedURL = model.storedLLMBaseURL() { llmBaseURL = storedURL }
        }
    }

    private var general: some View {
        Form {
            Picker("Visualizer theme", selection: Binding(
                get: { model.settings.selectedTheme },
                set: { model.settings.selectedTheme = $0 }
            )) {
                ForEach(PresentationCatalog.availableSections, id: \.id) { section in
                    Section(section.title) {
                        ForEach(section.themes, id: \.self) { theme in
                            Text(theme.displayName).tag(theme)
                        }
                    }
                }
            }
            Toggle("Show lock-screen clock", isOn: Binding(
                get: { model.settings.showsClock },
                set: { model.settings.showsClock = $0 }
            ))
            Toggle("Pause ambient motion", isOn: Binding(
                get: { model.settings.ambientMotionPaused },
                set: { model.settings.ambientMotionPaused = $0 }
            ))
            Toggle("Show Lyromorph in the Dock", isOn: Binding(
                get: { model.settings.showDockIcon },
                set: { model.settings.showDockIcon = $0 }
            ))
            Button("Run Permission Setup") { model.presentOnboarding() }

            Section("Playback & System") {
                Picker("Playback source", selection: Binding(
                    get: { model.settings.playbackSource },
                    set: { model.settings.playbackSource = $0 }
                )) {
                    ForEach(PlaybackSourcePreference.allCases, id: \.self) { source in
                        Text(source.displayName).tag(source)
                    }
                }
                Toggle("Launch at login", isOn: Binding(
                    get: { model.settings.launchAtLogin },
                    set: { model.settings.launchAtLogin = $0 }
                ))
                if let error = model.launchAtLoginError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                Picker("Auto-hide when paused", selection: Binding(
                    get: { model.settings.autoHideWhenPausedSeconds },
                    set: { model.settings.autoHideWhenPausedSeconds = $0 }
                )) {
                    Text("Off").tag(TimeInterval(0))
                    Text("15 seconds").tag(TimeInterval(15))
                    Text("30 seconds").tag(TimeInterval(30))
                    Text("60 seconds").tag(TimeInterval(60))
                    Text("2 minutes").tag(TimeInterval(120))
                }
            }

            Section("Floating Lyrics & Mini-Player") {
                Toggle("Enable floating desktop lyrics", isOn: Binding(
                    get: { model.settings.floatingLyrics.isEnabled },
                    set: { model.settings.floatingLyrics.isEnabled = $0 }
                ))
                Toggle("Click-through floating lyrics", isOn: Binding(
                    get: { model.settings.floatingLyrics.clickThrough },
                    set: { model.settings.floatingLyrics.clickThrough = $0 }
                ))
                Picker("Floating position", selection: Binding(
                    get: { model.settings.floatingLyrics.position },
                    set: { model.settings.floatingLyrics.position = $0 }
                )) {
                    ForEach(FloatingLyricsPosition.allCases, id: \.self) { pos in
                        Text(pos.displayName).tag(pos)
                    }
                }
                Slider(
                    value: Binding(
                        get: { model.settings.floatingLyrics.opacity },
                        set: { model.settings.floatingLyrics.opacity = $0 }
                    ),
                    in: 0.4...1.0,
                    step: 0.05
                ) {
                    Text("HUD opacity")
                    Text("\(Int((model.settings.floatingLyrics.opacity * 100).rounded()))%")
                        .font(.system(size: 12, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Toggle("Show compact mini-player pill", isOn: Binding(
                    get: { model.settings.miniPlayer.isEnabled },
                    set: { model.settings.miniPlayer.isEnabled = $0 }
                ))
                Toggle("Pin mini-player beside notch", isOn: Binding(
                    get: { model.settings.miniPlayer.pinBesideNotch },
                    set: { model.settings.miniPlayer.pinBesideNotch = $0 }
                ))
                Toggle("Keep player window on top", isOn: Binding(
                    get: { model.settings.miniPlayer.floatPlayerWindowOnTop },
                    set: { model.settings.miniPlayer.floatPlayerWindowOnTop = $0 }
                ))
            }

            Section("Lyrics & Display") {
                Toggle("Show romanized lyric subtitles", isOn: Binding(
                    get: { model.settings.showRomanization },
                    set: { model.settings.showRomanization = $0 }
                ))
                Toggle("Live on-device lyric translation", isOn: Binding(
                    get: { model.settings.showLyricTranslation },
                    set: { model.settings.showLyricTranslation = $0 }
                ))
                Picker("Translation language", selection: Binding(
                    get: { model.settings.translationTargetLanguage },
                    set: { model.settings.translationTargetLanguage = $0 }
                )) {
                    Text("English").tag("en")
                    Text("Spanish").tag("es")
                    Text("French").tag("fr")
                    Text("German").tag("de")
                    Text("Japanese").tag("ja")
                    Text("Korean").tag("ko")
                    Text("Hindi").tag("hi")
                }
                if !model.translationStatus.isEmpty {
                    Text(model.translationStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Toggle("Show active lyric in menu bar", isOn: Binding(
                    get: { model.settings.showMenuBarLyricTicker },
                    set: { model.settings.showMenuBarLyricTicker = $0 }
                ))
                Toggle("Show diagnostics HUD", isOn: Binding(
                    get: { model.settings.showDiagnosticsHUD },
                    set: { model.settings.showDiagnosticsHUD = $0 }
                ))
                Toggle("Battery-aware frame pacing (30 FPS on battery)", isOn: Binding(
                    get: { model.settings.batterySaverFramePacing },
                    set: { model.settings.batterySaverFramePacing = $0 }
                ))
                Text("Drops Metal shader updates to 30 FPS on battery or Low Power Mode to save energy; keeps 60 FPS on AC power.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("Smart auto-theme by track energy", isOn: Binding(
                    get: { model.settings.autoThemeByEnergy },
                    set: { model.settings.autoThemeByEnergy = $0 }
                ))
                HStack {
                    Text("Pinned track themes: \(model.settings.pinnedThemesByTrackID.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear Pins") { model.clearPinnedTrackThemes() }
                        .controlSize(.small)
                        .disabled(model.settings.pinnedThemesByTrackID.isEmpty)
                }
            }

            Section("Live Desktop Wallpaper") {
                Toggle("Enable live desktop wallpaper", isOn: Binding(
                    get: { model.settings.desktopWallpaper.isEnabled },
                    set: { model.settings.desktopWallpaper.isEnabled = $0 }
                ))
                Toggle("Dim wallpaper when paused", isOn: Binding(
                    get: { model.settings.desktopWallpaper.dimWhenPaused },
                    set: { model.settings.desktopWallpaper.dimWhenPaused = $0 }
                ))
                Slider(
                    value: Binding(
                        get: { model.settings.desktopWallpaper.opacity },
                        set: { model.settings.desktopWallpaper.opacity = $0 }
                    ),
                    in: 0.25...1.0,
                    step: 0.05
                ) {
                    Text("Wallpaper opacity")
                    Text("\(Int((model.settings.desktopWallpaper.opacity * 100).rounded()))%")
                        .font(.system(size: 12, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Text("Renders click-through ambient visuals behind your desktop icons across all displays.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Track Toast & Menu-Bar Waveform") {
                Toggle("Show track-change toast banner", isOn: Binding(
                    get: { model.settings.notificationToast.isEnabled },
                    set: { model.settings.notificationToast.isEnabled = $0 }
                ))
                Slider(
                    value: Binding(
                        get: { model.settings.notificationToast.durationSeconds },
                        set: { model.settings.notificationToast.durationSeconds = $0 }
                    ),
                    in: 1.5...8.0,
                    step: 0.5
                ) {
                    Text("Toast duration")
                    Text("\(model.settings.notificationToast.durationSeconds, specifier: "%.1f")s")
                        .font(.system(size: 12, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Toggle("Show live waveform in menu bar", isOn: Binding(
                    get: { model.settings.notificationToast.showMenuBarWaveform },
                    set: { model.settings.notificationToast.showMenuBarWaveform = $0 }
                ))
            }

            Section("Theme Rotation Deck") {
                Toggle("Auto-cycle curated themes", isOn: Binding(
                    get: { model.settings.themeRotation.isEnabled },
                    set: { model.settings.themeRotation.isEnabled = $0 }
                ))
                Picker("Cycle trigger", selection: Binding(
                    get: { model.settings.themeRotation.trigger },
                    set: { model.settings.themeRotation.trigger = $0 }
                )) {
                    ForEach(ThemeRotationTrigger.allCases, id: \.self) { trigger in
                        Text(trigger.displayName).tag(trigger)
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .leading)], spacing: 6) {
                    ForEach(ThemeRotationConfig.defaultThemes, id: \.self) { theme in
                        Toggle(theme.displayName, isOn: Binding(
                            get: { model.settings.themeRotation.themes.contains(theme) },
                            set: { included in
                                var list = model.settings.themeRotation.themes
                                if included {
                                    if !list.contains(theme) { list.append(theme) }
                                } else {
                                    list.removeAll { $0 == theme }
                                }
                                model.settings.themeRotation.themes = list
                            }
                        ))
                        .font(.caption)
                    }
                }
            }

            Section("Tempo & Sleep Timer") {
                Toggle("Tempo-locked breathing animation", isOn: Binding(
                    get: { model.settings.tempoLockedBreathing },
                    set: { model.settings.tempoLockedBreathing = $0 }
                ))
                if let bpm = model.detectedBPM {
                    Text("Detected tempo: \(Int(bpm.rounded())) BPM")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    ForEach([15, 30, 45, 60], id: \.self) { mins in
                        Button("\(mins)m") { model.startSleepTimer(.minutes(mins)) }
                            .controlSize(.small)
                    }
                    Button("End of Track") { model.startSleepTimer(.endOfTrack) }
                        .controlSize(.small)
                    if model.sleepTimerMode != .off {
                        Button("Cancel") { model.cancelSleepTimer() }
                            .controlSize(.small)
                    }
                }
                if let remaining = model.sleepTimerRemainingSeconds {
                    Text("Sleep timer active: \(SleepTimerPolicy.formattedRemaining(remaining)) remaining (15s gentle fade-out)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if model.sleepTimerMode == .endOfTrack {
                    Text("Sleep timer active: pausing at end of current track.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Automation URLs (lyromorph://)") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("lyromorph://open · toggle-display · toggle-floating · toggle-mini · toggle-wallpaper")
                    Text("lyromorph://lyrics · export-card · theme/<id> · scene/<name> · sleep/<minutes|off>")
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            }

            Section("Audio Reactivity") {
                Slider(
                    value: Binding(
                        get: { model.settings.audioGain.sensitivity },
                        set: { model.settings.audioGain.sensitivity = $0 }
                    ),
                    in: AudioGainSettings.sensitivityRange,
                    step: 0.05
                ) {
                    Text("Audio sensitivity")
                    Text("\(model.settings.audioGain.sensitivity, specifier: "%.2f")×")
                        .font(.system(size: 12, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Slider(
                    value: Binding(
                        get: { model.settings.audioGain.noiseGate },
                        set: { model.settings.audioGain.noiseGate = $0 }
                    ),
                    in: AudioGainSettings.noiseGateRange,
                    step: 0.01
                ) {
                    Text("Noise gate")
                    Text("\(model.settings.audioGain.noiseGate, specifier: "%.2f")")
                        .font(.system(size: 12, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Text("Tunes live Music.app audio response without altering ambient fallback visuals.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Reset Audio Tuning") {
                    model.settings.audioGain = AudioGainSettings()
                }
            }

            Section("Scene Profiles") {
                HStack(spacing: 8) {
                    TextField("New scene profile name", text: $newSceneProfileName)
                    Button("Save Current Scene") {
                        if model.saveCurrentAsSceneProfile(name: newSceneProfileName) != nil {
                            newSceneProfileName = ""
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(newSceneProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                ForEach(model.allSceneProfiles) { profile in
                    HStack(spacing: 10) {
                        Image(systemName: profile.isBuiltIn ? "rectangle.stack" : "star.fill")
                            .font(.caption)
                            .foregroundStyle(profile.isBuiltIn ? Color.secondary : Color.accentColor)
                            .frame(width: 16)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.name)
                                .font(.system(size: 13, weight: .medium))
                            Text("\(profile.theme.displayName) · \(profile.backgroundMode.displayName)\(profile.showsClock ? " · Clock" : "")\(profile.edgeGlowEnabled ? " · Glow" : "")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Apply") { model.applySceneProfile(profile) }
                            .controlSize(.small)
                        if !profile.isBuiltIn {
                            Button("Delete", role: .destructive) {
                                model.deleteSceneProfile(id: profile.id)
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var displays: some View {
        Form {
            Picker("Dedicated layout", selection: Binding(
                get: { model.settings.displayMode },
                set: { model.selectDisplayMode($0) }
            )) {
                Text("Single display").tag(DisplayMode.single)
                Text("Mirror all displays").tag(DisplayMode.mirrored)
                Text("MacBook controls + external lyrics").tag(DisplayMode.split)
            }
            .pickerStyle(.radioGroup)
            Slider(value: Binding(
                get: { model.settings.screensaverTimeout },
                set: { model.settings.screensaverTimeout = $0 }
            ), in: 30...900, step: 30) {
                Text("Idle timeout: \(Int(model.settings.screensaverTimeout / 60)) min")
            }
            Toggle("Non-lockscreen Visibility", isOn: Binding(
                get: { model.settings.nonLockscreenVisibility },
                set: { model.settings.nonLockscreenVisibility = $0 }
            ))
            Toggle("Mirror content across enabled displays", isOn: Binding(
                get: { model.resolvedDisplayConfiguration().mirrored },
                set: { model.setDisplayMirrored($0) }
            ))
            let connectedDisplays = model.displays.connectedDisplays()
            let displayLabels = DisplayLabeler.labels(for: connectedDisplays)
            let displayConfig = model.resolvedDisplayConfiguration()
            ForEach(connectedDisplays, id: \.id) { display in
                Toggle(displayLabels[display.id] ?? display.name, isOn: Binding(
                    get: { displayConfig.isEnabled(for: display.id, defaultEnabled: display.isMain) },
                    set: { model.setDisplayEnabled($0, for: display.id) }
                ))
            }
            Toggle("Allow clock-only screensaver while paused", isOn: Binding(
                get: { model.settings.allowScreensaverWhenPaused },
                set: { model.settings.allowScreensaverWhenPaused = $0 }
            ))
            Toggle("Keep screen awake during playback", isOn: Binding(
                get: { model.settings.keepAwakeDuringPlayback },
                set: { model.settings.keepAwakeDuringPlayback = $0 }
            ))
            Toggle("Lock screen player", isOn: Binding(
                get: { model.settings.screensaverPlayerEnabled },
                set: { model.settings.screensaverPlayerEnabled = $0 }
            ))
            Text(MenuBarContentView.screensaverHelpText)
                .font(.caption)
                .foregroundStyle(.secondary)
            LabeledContent("Global display shortcut") {
                HStack {
                    Text(shortcutDescription)
                    ShortcutRecorder(shortcut: Binding(
                        get: { model.settings.globalShortcut },
                        set: { model.settings.globalShortcut = $0 }
                    ))
                    Button("Clear") { model.settings.globalShortcut = nil }
                }
            }
            Text("Screensavers start only after the idle timeout. Any key or mouse movement beyond 12 points dismisses them.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }

    private var advanced: some View {
        Form {
            Section("Personal Apple TTML") {
                Toggle("Prefer word-synced Apple TTML", isOn: Binding(
                    get: { model.settings.appleTTMLProviderEnabled },
                    set: { model.settings.appleTTMLProviderEnabled = $0 }
                ))
                SecureField("Media user token (Keychain only)", text: $mediaUserToken)
                    .textContentType(.password)
                    .onChange(of: mediaUserToken) { _, _ in mediaTokenDirty = true }
                    .disabled(isHybridBusy)
                if model.appleTokenNeedsRefresh {
                    Label("Token expired. Paste a fresh token and save.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.caption)
                }
            }
            Section("OpenAI-compatible / Ollama enrichment") {
                Toggle("Enable LLM enrichment", isOn: Binding(
                    get: { model.settings.llmEnrichmentEnabled },
                    set: { model.settings.llmEnrichmentEnabled = $0 }
                ))
                TextField("Base URL", text: $llmBaseURL)
                    .disabled(isHybridBusy)
                if let error = model.hybridCredentialError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .accessibilityLabel("Connection error: \(error)")
                }
                SecureField("API key (optional for Ollama)", text: $llmAPIKey)
                    .onChange(of: llmAPIKey) { _, _ in llmKeyDirty = true }
                    .disabled(isHybridBusy)
                Text("HTTPS required except local Ollama. Lyrics are sent only when enabled; successful results are cached once per track.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Contextual location cards") {
                Toggle("Enable MapKit lookup for place names", isOn: Binding(
                    get: { model.settings.contextualLocationCardsEnabled },
                    set: { model.settings.contextualLocationCardsEnabled = $0 }
                ))
                Text("Disabled by default. When enabled, only the detected place name is queried via MapKit (never full lyric lines or track metadata). Local landmarks continue working offline.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                HStack {
                    Button("Save Credentials") {
                        Task {
                            let saved = await model.saveHybridCredentials(
                                mediaUserToken: mediaTokenDirty ? mediaUserToken : nil,
                                llmAPIKey: llmKeyDirty ? llmAPIKey : nil,
                                llmBaseURL: llmBaseURL
                            )
                            if saved {
                                if mediaTokenDirty { mediaUserToken = "" }
                                if llmKeyDirty { llmAPIKey = "" }
                                mediaTokenDirty = false
                                llmKeyDirty = false
                            }
                        }
                    }
                    .disabled(isHybridBusy)
                    Button {
                        Task {
                            if await model.saveHybridCredentials(
                                llmAPIKey: llmKeyDirty ? llmAPIKey : nil,
                                llmBaseURL: llmBaseURL
                            ) {
                                await model.testHybridConnection()
                            }
                        }
                    } label: {
                        if model.isTestingHybridConnection {
                            HStack {
                                ProgressView().controlSize(.small)
                                Text("Testing…")
                            }
                        } else {
                            Text("Test Connection")
                        }
                    }
                    .disabled(isHybridBusy)
                    Button("Clear Track Cache") { Task { await model.clearTrackCache() } }
                }
                if !model.connectionTestStatus.isEmpty {
                    Text(model.connectionTestStatus).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var isHybridBusy: Bool {
        model.isTestingHybridConnection || model.isSavingHybridCredentials
    }

    private var shortcutDescription: String {
        guard let shortcut = model.settings.globalShortcut else { return "Disabled" }
        var result = ""
        if shortcut.modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if shortcut.modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if shortcut.modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if shortcut.modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        result += shortcut.keyCode == 49 ? "Space" : "Key \(shortcut.keyCode)"
        return result
    }
}

private enum SettingsTab: Hashable {
    case general, visuals, displays, advanced
}

private struct ShortcutRecorder: NSViewRepresentable {
    @Binding var shortcut: GlobalShortcut?
    func makeNSView(context: Context) -> ShortcutCaptureView {
        let view = ShortcutCaptureView()
        view.onCapture = { shortcut = $0 }
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.button)
        view.setAccessibilityLabel("Record global display shortcut")
        view.setAccessibilityHelp("Click, then press a shortcut. Tab moves focus. Escape clears the shortcut.")
        return view
    }
    func updateNSView(_ view: ShortcutCaptureView, context: Context) {}
}

private final class ShortcutCaptureView: NSView {
    var onCapture: (GlobalShortcut?) -> Void = { _ in }
    override var acceptsFirstResponder: Bool { true }
    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self) }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 48 {
            if event.modifierFlags.contains(.shift) {
                window?.selectPreviousKeyView(nil)
            } else {
                window?.selectNextKeyView(nil)
            }
            return
        }
        if event.keyCode == 53 {
            onCapture(nil)
            return
        }
        var modifiers: UInt32 = 0
        if event.modifierFlags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if event.modifierFlags.contains(.option) { modifiers |= UInt32(optionKey) }
        if event.modifierFlags.contains(.control) { modifiers |= UInt32(controlKey) }
        if event.modifierFlags.contains(.shift) { modifiers |= UInt32(shiftKey) }
        onCapture(GlobalShortcut(keyCode: UInt32(event.keyCode), modifiers: modifiers))
    }
}
