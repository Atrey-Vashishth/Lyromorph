import AppKit
import SwiftUI
import LyromorphCore
import LyromorphVisuals

struct MenuBarContentView: View {
    let model: AppModel
    @Environment(\.openSettings) private var openSettings
    @State private var scrubbing = PlaybackScrubbing()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Section("Now Playing") {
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

                if model.playback.duration > 0 {
                    Slider(
                        value: Binding(
                            get: { scrubbing.position ?? model.playback.position },
                            set: { scrubbing.update($0) }
                        ),
                        in: 0...max(1, model.playback.duration),
                        onEditingChanged: { editing in
                            if !editing {
                                completeScrubbing(&scrubbing) { model.transportActions().seek($0) }
                            }
                        }
                    )
                    .accessibilityLabel("Playback position")
                    .accessibilityValue("\(formatPlaybackTime(scrubbing.position ?? model.playback.position)) of \(formatPlaybackTime(model.playback.duration))")
                    HStack {
                        Text(formatPlaybackTime(scrubbing.position ?? model.playback.position))
                        Spacer()
                        Text(formatPlaybackTime(model.playback.duration))
                    }
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    Button("Previous", action: model.transportActions().previous)
                        .frame(minWidth: 44, minHeight: 44)
                    Button(model.playback.isPlaying ? "Pause" : "Play", action: model.transportActions().playPause)
                        .frame(minWidth: 44, minHeight: 44)
                    Button("Next", action: model.transportActions().next)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }

            Section("Display") {
                Picker("Theme", selection: Binding(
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
                Picker("Display", selection: Binding(
                    get: { model.settings.displayMode },
                    set: { model.selectDisplayMode($0) }
                )) {
                    Text("Single").tag(DisplayMode.single)
                    Text("Mirror").tag(DisplayMode.mirrored)
                    Text("Split").tag(DisplayMode.split)
                }

                Button("Open Lyromorph") { model.presentControlWindow() }
                Button(model.lifecycle == .menuBarIdle ? "Launch Dedicated Display" : "Hide Dedicated Display") {
                    model.toggleDedicatedDisplay()
                }
                Button("Activate Screensaver Now") { model.activateScreensaver() }
            }

            Section("Support") {
                Button("Edge Glow Settings…") { model.presentGlowSettings() }
                Button("Permission Setup…") { model.presentOnboarding() }
                Button("Report a Bug") { NSWorkspace.shared.open(SupportContact.bugReportURL) }
                Button("Settings…") { openSettings() }
                Divider()
                Button("Quit Lyromorph") { NSApplication.shared.terminate(nil) }
            }
        }
        .padding(8)
        .frame(width: 300)
        .onChange(of: model.playback.track?.persistentID) { _, _ in scrubbing.reset() }
    }
}
