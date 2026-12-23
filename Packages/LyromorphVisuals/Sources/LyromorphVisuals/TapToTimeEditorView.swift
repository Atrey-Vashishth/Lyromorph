import AppKit
import SwiftUI
import UniformTypeIdentifiers
import LyromorphCore

public struct TapToTimeEditorView: View {
    public let trackTitle: String
    public let trackDuration: TimeInterval
    public let initialLines: [String]
    public let currentPosition: () -> TimeInterval
    public let isPlaying: Bool
    public let hasActiveTrack: Bool
    public let onSeek: ((TimeInterval) -> Void)?
    public let onTogglePlayPause: () -> Void
    public let onSave: (TimedTrackLyrics) -> Void
    public let onDismiss: () -> Void

    @State private var session: TapToTimeSession
    @State private var rawDraftText: String
    @State private var isEditingDraft: Bool
    @State private var statusMessage = ""
    @State private var confirmDiscardStamps = false
    @State private var confirmPartialSave = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        trackTitle: String,
        trackDuration: TimeInterval,
        initialLines: [String],
        currentPosition: @escaping () -> TimeInterval,
        isPlaying: Bool,
        hasActiveTrack: Bool = true,
        onSeek: ((TimeInterval) -> Void)? = nil,
        onTogglePlayPause: @escaping () -> Void,
        onSave: @escaping (TimedTrackLyrics) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.trackTitle = trackTitle
        self.trackDuration = trackDuration
        self.initialLines = initialLines
        self.currentPosition = currentPosition
        self.isPlaying = isPlaying
        self.hasActiveTrack = hasActiveTrack
        self.onSeek = onSeek
        self.onTogglePlayPause = onTogglePlayPause
        self.onSave = onSave
        self.onDismiss = onDismiss
        _session = State(initialValue: TapToTimeSession(lines: initialLines))
        _rawDraftText = State(initialValue: initialLines.joined(separator: "\n"))
        _isEditingDraft = State(initialValue: initialLines.isEmpty)
    }

    private var hasDraftLines: Bool {
        rawDraftText.components(separatedBy: .newlines).contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tap-to-Time Sync")
                        .font(.system(size: 15, weight: .semibold))
                    Text(trackTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                if !isEditingDraft {
                    TimelineView(.periodic(from: .now, by: 0.1)) { _ in
                        let pos = formatPlaybackTime(currentPosition())
                        let dur = trackDuration > 0 ? " / \(formatPlaybackTime(trackDuration))" : ""
                        Text("\(pos)\(dur)  ·  \(session.timestamps.count)/\(session.lines.count)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.78))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(.white.opacity(0.08)))
                    }
                }
                Button(isEditingDraft ? "Start Stamping" : "Edit Text") {
                    if isEditingDraft {
                        let parsed = rawDraftText.components(separatedBy: .newlines)
                        session = TapToTimeSession(lines: parsed)
                        isEditingDraft = false
                    } else if !session.timestamps.isEmpty {
                        confirmDiscardStamps = true
                    } else {
                        rawDraftText = session.lines.joined(separator: "\n")
                        isEditingDraft = true
                    }
                }
                .controlSize(.small)
                .disabled(isEditingDraft && !hasDraftLines)
                Button("Close", action: onDismiss)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(16)

            if !hasActiveTrack {
                Label("Start playing a track to save synced lyrics.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider().overlay(.white.opacity(0.1))

            if isEditingDraft {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Paste plain lyrics (one line per lyric), then click Start Stamping.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextEditor(text: $rawDraftText)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(.white.opacity(0.05)))
                        .accessibilityLabel("Lyrics text editor")
                }
                .padding(16)
                .frame(maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(session.lines.enumerated()), id: \.offset) { index, line in
                                let isStamped = index < session.timestamps.count
                                let isCurrent = index == session.nextLineIndex
                                HStack(spacing: 10) {
                                    Text(isStamped ? formatPlaybackTime(session.timestamps[index]) : "--:--")
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(isStamped ? Color.accentColor : .secondary)
                                        .frame(width: 44, alignment: .leading)
                                    Text(line)
                                        .font(.system(size: 13.5, weight: isCurrent ? .bold : .regular))
                                        .foregroundStyle(isCurrent ? .white : (isStamped ? .white.opacity(0.75) : .white.opacity(0.45)))
                                        .lineLimit(2)
                                    Spacer()
                                }
                                .id(index)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(isCurrent ? Color.accentColor.opacity(0.22) : .clear)
                                )
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: session.nextLineIndex) { _, nextIdx in
                        if nextIdx < session.lines.count {
                            if reduceMotion {
                                proxy.scrollTo(nextIdx, anchor: .center)
                            } else {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    proxy.scrollTo(nextIdx, anchor: .center)
                                }
                            }
                        }
                    }
                }
            }

            Divider().overlay(.white.opacity(0.1))

            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    Button(action: onTogglePlayPause) {
                        Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                    }
                    if let onSeek {
                        Button {
                            onSeek(max(0, currentPosition() - 5))
                        } label: {
                            Label("-5s", systemImage: "gobackward.5")
                        }
                        .help("Rewind 5 seconds")
                        .accessibilityLabel("Rewind 5 seconds")
                    }
                    if !isEditingDraft {
                        Button("Undo") { session.stepBack() }
                            .disabled(session.timestamps.isEmpty)
                            .keyboardShortcut("z", modifiers: .command)
                            .help("Undo last timestamp (⌘Z)")
                        if session.isComplete {
                            Button("Stamp Line") {}
                                .disabled(true)
                        } else {
                            Button("Stamp Line") {
                                session.stampCurrentLine(at: currentPosition())
                            }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut(.downArrow, modifiers: [])
                            .help("Stamp current line (↓)")
                        }
                    }
                    Spacer()
                    Button("Export .lrc…") { exportLRC() }
                        .disabled(session.timestamps.isEmpty)
                    if session.isComplete && hasActiveTrack && !isEditingDraft {
                        Button("Save & Apply") {
                            let timed = session.buildTimedLyrics(trackDuration: trackDuration)
                            onSave(timed)
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button("Save & Apply") {
                            if session.isComplete {
                                let timed = session.buildTimedLyrics(trackDuration: trackDuration)
                                onSave(timed)
                            } else {
                                confirmPartialSave = true
                            }
                        }
                        .disabled(session.timestamps.isEmpty || !hasActiveTrack)
                    }
                }
                HStack {
                    Text(isEditingDraft ? "One lyric line per row." : "Shortcuts: ↓ Stamp Line · ⌘Z Undo")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !statusMessage.isEmpty {
                        Text(statusMessage)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
            .padding(14)
        }
        .frame(width: 600, height: 500)
        .background(Color(red: 0.055, green: 0.055, blue: 0.06))
        .environment(\.colorScheme, .dark)
        .confirmationDialog("Edit lyrics text?", isPresented: $confirmDiscardStamps, titleVisibility: .visible) {
            Button("Discard Stamps & Edit", role: .destructive) {
                rawDraftText = session.lines.joined(separator: "\n")
                session = TapToTimeSession(lines: session.lines)
                isEditingDraft = true
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Editing the lyrics text will clear all \(session.timestamps.count) stamped timestamps.")
        }
        .confirmationDialog("Save partial lyrics?", isPresented: $confirmPartialSave, titleVisibility: .visible) {
            Button("Save \(session.timestamps.count) Stamped Lines") {
                let timed = session.buildTimedLyrics(trackDuration: trackDuration)
                onSave(timed)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            let omitted = max(0, session.lines.count - session.timestamps.count)
            Text("\(omitted) unstamped line\(omitted == 1 ? "" : "s") will be omitted from the saved lyrics.")
        }
    }

    private func exportLRC() {
        let lrc = session.exportLRC()
        guard !lrc.isEmpty else { return }
        let panel = NSSavePanel()
        if let lrcType = UTType(filenameExtension: "lrc") {
            panel.allowedContentTypes = [lrcType]
        }
        let safeTitle = trackTitle.replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "\(safeTitle).lrc"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try lrc.write(to: url, atomically: true, encoding: .utf8)
                statusMessage = "Exported \(url.lastPathComponent)"
            } catch {
                statusMessage = "Export failed"
            }
        }
    }
}
