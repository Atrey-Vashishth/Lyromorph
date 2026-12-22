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
    public let onTogglePlayPause: () -> Void
    public let onSave: (TimedTrackLyrics) -> Void
    public let onDismiss: () -> Void

    @State private var session: TapToTimeSession
    @State private var rawDraftText: String
    @State private var isEditingDraft: Bool
    @State private var statusMessage = ""

    public init(
        trackTitle: String,
        trackDuration: TimeInterval,
        initialLines: [String],
        currentPosition: @escaping () -> TimeInterval,
        isPlaying: Bool,
        onTogglePlayPause: @escaping () -> Void,
        onSave: @escaping (TimedTrackLyrics) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.trackTitle = trackTitle
        self.trackDuration = trackDuration
        self.initialLines = initialLines
        self.currentPosition = currentPosition
        self.isPlaying = isPlaying
        self.onTogglePlayPause = onTogglePlayPause
        self.onSave = onSave
        self.onDismiss = onDismiss
        _session = State(initialValue: TapToTimeSession(lines: initialLines))
        _rawDraftText = State(initialValue: initialLines.joined(separator: "\n"))
        _isEditingDraft = State(initialValue: initialLines.isEmpty)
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
                Button(isEditingDraft ? "Start Stamping" : "Edit Text") {
                    if isEditingDraft {
                        let parsed = rawDraftText.components(separatedBy: .newlines)
                        session = TapToTimeSession(lines: parsed)
                        isEditingDraft = false
                    } else {
                        rawDraftText = session.lines.joined(separator: "\n")
                        isEditingDraft = true
                    }
                }
                .controlSize(.small)
                Button("Close", action: onDismiss)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(16)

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
                                        .foregroundStyle(isCurrent ? .white : (isStamped ? .white.opacity(0.75) : .white.opacity(0.42)))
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
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo(nextIdx, anchor: .center)
                            }
                        }
                    }
                }
            }

            Divider().overlay(.white.opacity(0.1))

            HStack(spacing: 8) {
                Button(action: onTogglePlayPause) {
                    Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                }
                if !isEditingDraft {
                    Button("Undo") { session.stepBack() }
                        .disabled(session.timestamps.isEmpty)
                    Button("Stamp Line") {
                        session.stampCurrentLine(at: currentPosition())
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(session.isComplete)
                    .keyboardShortcut(.downArrow, modifiers: [])
                }
                Spacer()
                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button("Export .lrc…") { exportLRC() }
                    .disabled(session.timestamps.isEmpty)
                Button("Save & Apply") {
                    let timed = session.buildTimedLyrics(trackDuration: trackDuration)
                    onSave(timed)
                }
                .buttonStyle(.borderedProminent)
                .disabled(session.timestamps.isEmpty)
            }
            .padding(14)
        }
        .frame(width: 580, height: 480)
        .background(Color(red: 0.055, green: 0.055, blue: 0.06))
        .environment(\.colorScheme, .dark)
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
