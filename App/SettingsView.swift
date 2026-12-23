import AppKit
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
    @State private var cacheClearedStatus = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TabView(selection: $selectedTab) {
            general
                .tabItem { Label("General", systemImage: "slider.horizontal.3") }
                .tag(SettingsTab.general)
            overlays
                .tabItem { Label("Overlays", systemImage: "macwindow.on.rectangle") }
                .tag(SettingsTab.overlays)
            lyricsAndAudio
                .tabItem { Label("Lyrics & Audio", systemImage: "waveform") }
                .tag(SettingsTab.lyricsAndAudio)
            VisualSettingsPanel(
                settings: Binding(
                    get: { model.settings },
                    set: { model.settings = $0 }
                ),
                embeddedInSettings: true,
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
        .frame(width: 720, height: 580)
        .task {
            if let storedURL = model.storedLLMBaseURL() { llmBaseURL = storedURL }
        }
    }

    private var general: some View {
        Form {
            Section("Theme & Scenes") {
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

            Section("Theme Rotation Deck") {
                Toggle("Auto-cycle curated themes", isOn: Binding(
                    get: { model.settings.themeRotation.isEnabled },
                    set: { model.settings.themeRotation.isEnabled = $0 }
                ))
                Group {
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
                .disabled(!model.settings.themeRotation.isEnabled)
            }

            Section("Playback & System") {
                Picker("Playback source", selection: Binding(
                    get: { model.settings.playbackSource },
                    set: { model.settings.playbackSource = $0 }
                )) {
                    ForEach(PlaybackSourcePreference.allCases, id: \.self) { source in
                        Text(source.displayName).tag(source)
                    }
                }
                Toggle("Show Lyromorph in the Dock", isOn: Binding(
                    get: { model.settings.showDockIcon },
                    set: { model.settings.showDockIcon = $0 }
                ))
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
                Button("Run Permission Setup") { model.presentOnboarding() }
            }

            Section("Tempo & Sleep Timer") {
                Toggle("Tempo-locked breathing animation", isOn: Binding(
                    get: { model.settings.tempoLockedBreathing },
                    set: { model.settings.tempoLockedBreathing = $0 }
                ))
                .disabled(reduceMotion)
                if let bpm = model.detectedBPM {
                    Text("Detected tempo: \(Int(bpm.rounded())) BPM")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    ForEach([15, 30, 45, 60], id: \.self) { mins in
                        if model.sleepTimerMode == .minutes(mins) {
                            Button("\(mins)m") { model.startSleepTimer(.minutes(mins)) }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                        } else {
                            Button("\(mins)m") { model.startSleepTimer(.minutes(mins)) }
                                .controlSize(.small)
                        }
                    }
                    if model.sleepTimerMode == .endOfTrack {
                        Button("End of Track") { model.startSleepTimer(.endOfTrack) }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                    } else {
                        Button("End of Track") { model.startSleepTimer(.endOfTrack) }
                            .controlSize(.small)
                    }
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

    private var overlays: some View {
        Form {
            Section("Floating Lyrics HUD") {
                Toggle("Enable floating desktop lyrics", isOn: Binding(
                    get: { model.settings.floatingLyrics.isEnabled },
                    set: { model.settings.floatingLyrics.isEnabled = $0 }
                ))
                Group {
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
                        Text("Backdrop opacity")
                        Text("\(Int((model.settings.floatingLyrics.opacity * 100).rounded()))%")
                            .font(.system(size: 12, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!model.settings.floatingLyrics.isEnabled)
            }

            Section("Mini-Player & Player Window") {
                Toggle("Show compact mini-player pill", isOn: Binding(
                    get: { model.settings.miniPlayer.isEnabled },
                    set: { model.settings.miniPlayer.isEnabled = $0 }
                ))
                Toggle("Pin mini-player beside notch", isOn: Binding(
                    get: { model.settings.miniPlayer.pinBesideNotch },
                    set: { model.settings.miniPlayer.pinBesideNotch = $0 }
                ))
                .disabled(!model.settings.miniPlayer.isEnabled)
                Toggle("Keep player window on top", isOn: Binding(
                    get: { model.settings.miniPlayer.floatPlayerWindowOnTop },
                    set: { model.settings.miniPlayer.floatPlayerWindowOnTop = $0 }
                ))
            }

            Section("Live Desktop Wallpaper") {
                Toggle("Enable live desktop wallpaper", isOn: Binding(
                    get: { model.settings.desktopWallpaper.isEnabled },
                    set: { model.settings.desktopWallpaper.isEnabled = $0 }
                ))
                Group {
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
                }
                .disabled(!model.settings.desktopWallpaper.isEnabled)
                Text("Renders click-through ambient visuals behind your desktop icons across all displays.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Track Toast & Menu Bar") {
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
                .disabled(!model.settings.notificationToast.isEnabled)
                Toggle("Show active lyric in menu bar", isOn: Binding(
                    get: { model.settings.showMenuBarLyricTicker },
                    set: { model.settings.showMenuBarLyricTicker = $0 }
                ))
                Toggle("Show live waveform in menu bar", isOn: Binding(
                    get: { model.settings.notificationToast.showMenuBarWaveform },
                    set: { model.settings.notificationToast.showMenuBarWaveform = $0 }
                ))
            }
        }
        .formStyle(.grouped)
    }

    private var lyricsAndAudio: some View {
        Form {
            Section("Subtitles & Translation") {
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
                .disabled(!model.settings.showLyricTranslation)
                if !model.translationStatus.isEmpty {
                    Text(model.translationStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Performance & Diagnostics") {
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

            Section("Automation URLs (lyromorph://)") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("lyromorph://open · toggle-display · toggle-floating · toggle-mini · toggle-wallpaper")
                    Text("lyromorph://lyrics · export-card · theme/<id> · scene/<name> · sleep/<minutes|off>")
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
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
                Text("Idle timeout: \(formattedIdleTimeout(model.settings.screensaverTimeout))")
            }
            Toggle("Show dedicated display outside screensaver", isOn: Binding(
                get: { model.settings.nonLockscreenVisibility },
                set: { model.settings.nonLockscreenVisibility = $0 }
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
                HStack(spacing: 8) {
                    Text(shortcutDescription)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(minWidth: 72, alignment: .leading)
                    ShortcutRecorder(shortcut: Binding(
                        get: { model.settings.globalShortcut },
                        set: { model.settings.globalShortcut = $0 }
                    ))
                    Button("Clear") { model.settings.globalShortcut = nil }
                        .disabled(model.settings.globalShortcut == nil)
                }
            }
            Text("Requires ⌘, ⌥, or ⌃ (or a function key). Screensavers start after the idle timeout; any key or mouse movement beyond 12 points dismisses them.")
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
                    Button("Clear Track Cache") {
                        Task {
                            await model.clearTrackCache()
                            cacheClearedStatus = "Cache cleared."
                            try? await Task.sleep(for: .seconds(3))
                            if cacheClearedStatus == "Cache cleared." {
                                cacheClearedStatus = ""
                            }
                        }
                    }
                }
                if !model.connectionTestStatus.isEmpty {
                    Text(model.connectionTestStatus).font(.caption).foregroundStyle(.secondary)
                }
                if !cacheClearedStatus.isEmpty {
                    Label(cacheClearedStatus, systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var isHybridBusy: Bool {
        model.isTestingHybridConnection || model.isSavingHybridCredentials
    }

    private func formattedIdleTimeout(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        let mins = total / 60
        let secs = total % 60
        if mins == 0 { return "\(secs) sec" }
        if secs == 0 { return "\(mins) min" }
        return "\(mins) min \(secs) sec"
    }

    private var shortcutDescription: String {
        guard let shortcut = model.settings.globalShortcut else { return "Disabled" }
        var result = ""
        if shortcut.modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if shortcut.modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if shortcut.modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if shortcut.modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        result += Self.keyLabel(for: shortcut.keyCode)
        return result
    }

    private static func keyLabel(for keyCode: UInt32) -> String {
        if let mapped = ansiKeyNames[keyCode] {
            return mapped
        }
        return "Key \(keyCode)"
    }

    private static let ansiKeyNames: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
        18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7",
        27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P",
        36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/",
        45: "N", 46: "M", 47: ".", 48: "Tab", 49: "Space", 50: "`", 51: "⌫",
        96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11",
        109: "F10", 111: "F12", 118: "F4", 120: "F2", 122: "F1"
    ]
}

private enum SettingsTab: Hashable {
    case general, overlays, lyricsAndAudio, visuals, displays, advanced
}

private struct ShortcutRecorder: NSViewRepresentable {
    @Binding var shortcut: GlobalShortcut?
    func makeNSView(context: Context) -> ShortcutCaptureView {
        let view = ShortcutCaptureView()
        view.onCapture = { shortcut = $0 }
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.button)
        view.setAccessibilityLabel("Record global display shortcut")
        view.setAccessibilityHelp("Click, then press a shortcut with Command, Option, or Control. Tab moves focus. Escape clears the shortcut.")
        return view
    }
    func updateNSView(_ view: ShortcutCaptureView, context: Context) {}
}

private final class ShortcutCaptureView: NSView {
    var onCapture: (GlobalShortcut?) -> Void = { _ in }
    private var isRecording = false

    override var acceptsFirstResponder: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 128, height: 24) }

    override func becomeFirstResponder() -> Bool {
        isRecording = true
        needsDisplay = true
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        isRecording = false
        needsDisplay = true
        return super.resignFirstResponder()
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
    }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 1, dy: 1)
        let path = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)
        (isRecording ? NSColor.controlAccentColor.withAlphaComponent(0.18) : NSColor.quaternaryLabelColor.withAlphaComponent(0.28)).setFill()
        path.fill()
        path.lineWidth = isRecording ? 1.5 : 1.0
        (isRecording ? NSColor.controlAccentColor : NSColor.separatorColor).setStroke()
        path.stroke()

        let title = isRecording ? "Press shortcut…" : "Click to record"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
            .foregroundColor: isRecording ? NSColor.labelColor : NSColor.secondaryLabelColor
        ]
        let size = (title as NSString).size(withAttributes: attrs)
        let point = NSPoint(x: (bounds.width - size.width) * 0.5, y: (bounds.height - size.height) * 0.5)
        (title as NSString).draw(at: point, withAttributes: attrs)
    }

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
            window?.makeFirstResponder(nil)
            return
        }
        var modifiers: UInt32 = 0
        if event.modifierFlags.contains(.command) { modifiers |= UInt32(cmdKey) }
        if event.modifierFlags.contains(.option) { modifiers |= UInt32(optionKey) }
        if event.modifierFlags.contains(.control) { modifiers |= UInt32(controlKey) }
        if event.modifierFlags.contains(.shift) { modifiers |= UInt32(shiftKey) }

        let functionKeys: Set<UInt16> = [96, 97, 98, 99, 100, 101, 103, 109, 111, 118, 120, 122]
        let hasPrimaryModifier = (modifiers & (UInt32(cmdKey) | UInt32(optionKey) | UInt32(controlKey))) != 0
        guard hasPrimaryModifier || functionKeys.contains(event.keyCode) else {
            NSSound.beep()
            return
        }
        onCapture(GlobalShortcut(keyCode: UInt32(event.keyCode), modifiers: modifiers))
        window?.makeFirstResponder(nil)
    }
}
