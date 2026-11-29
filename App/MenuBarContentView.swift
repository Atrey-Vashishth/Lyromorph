import AppKit
import SwiftUI
import LyromorphCore
import LyromorphVisuals

struct MenuBarContentView: View {
    let model: AppModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Group {
                if let track = model.playback.track {
                    Text(track.title).font(.headline).lineLimit(1)
                    Text("\(track.artist) — \(model.playback.isPlaying ? "Playing" : "Paused")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Lyromorph").font(.headline)
                    Text("Play something in Apple Music")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 4)

            Divider()
            Picker("Theme", selection: Binding(
                get: { model.settings.selectedTheme },
                set: { model.settings.selectedTheme = $0 }
            )) {
                ForEach(VisualizerThemeKind.allCases, id: \.self) { theme in
                    Text(theme.displayName).tag(theme)
                }
            }
            Picker("Display", selection: Binding(
                get: { model.settings.displayMode },
                set: { model.selectDisplayMode($0) }
            )) {
                Text("Single").tag(DisplayMode.single)
                Text("Mirror").tag(DisplayMode.mirrored)
                Text("Split").tag(DisplayMode.split)
            }

            Button(model.lifecycle == .menuBarIdle ? "Launch Dedicated Display" : "Hide Dedicated Display") {
                model.toggleDedicatedDisplay()
            }
            Button("Activate Screensaver Now") { model.activateScreensaver() }
            Divider()
            Button("Edge Glow Settings…") { model.showingGlowSettings = true }
            Button("Permission Setup…") { model.showingOnboarding = true }
            Button("Report a Bug") { NSWorkspace.shared.open(SupportContact.bugReportURL) }
            Button("Settings…") { openSettings() }
            Divider()
            Button("Quit Lyromorph") { NSApplication.shared.terminate(nil) }
        }
        .padding(8)
        .frame(width: 260)
        .sheet(isPresented: Binding(
            get: { model.showingOnboarding },
            set: { model.showingOnboarding = $0 }
        )) {
            OnboardingView(model: model)
        }
        .popover(isPresented: Binding(
            get: { model.showingGlowSettings },
            set: { model.showingGlowSettings = $0 }
        )) {
            EdgeGlowSettingsPopover(config: Binding(
                get: { model.settings.edgeGlow },
                set: { model.settings.edgeGlow = $0 }
            ))
        }
    }
}
