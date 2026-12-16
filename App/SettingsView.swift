import Carbon
import SwiftUI
import LyromorphCore
import LyromorphVisuals
import LyromorphLyrics

struct SettingsView: View {
    let model: AppModel
    @State private var mediaUserToken = ""
    @State private var mediaTokenDirty = false
    @State private var llmAPIKey = ""
    @State private var llmKeyDirty = false
    @State private var llmBaseURL = "http://localhost:11434"

    var body: some View {
        TabView {
            general
                .tabItem { Label("General", systemImage: "slider.horizontal.3") }
            EdgeGlowSettingsPopover(config: Binding(
                get: { model.settings.edgeGlow },
                set: { model.settings.edgeGlow = $0 }
            ))
            .tabItem { Label("Edge Glow", systemImage: "sparkles") }
            displays
                .tabItem { Label("Displays", systemImage: "display.2") }
            advanced
                .tabItem { Label("Advanced", systemImage: "key") }
        }
        .padding(18)
        .frame(width: 650, height: 540)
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
            Toggle("Allow clock-only screensaver while paused", isOn: Binding(
                get: { model.settings.allowScreensaverWhenPaused },
                set: { model.settings.allowScreensaverWhenPaused = $0 }
            ))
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
