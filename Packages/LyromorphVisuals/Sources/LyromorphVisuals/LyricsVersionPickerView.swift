import SwiftUI
import LyromorphCore

public struct LyricsVersionPickerView: View {
    public let trackTitle: String
    public let candidates: [LyricsCandidate]
    public let isLoading: Bool
    public let onSelect: (LyricsCandidate) -> Void
    public let onRefresh: () -> Void
    public let onDismiss: () -> Void

    public init(
        trackTitle: String,
        candidates: [LyricsCandidate],
        isLoading: Bool,
        onSelect: @escaping (LyricsCandidate) -> Void,
        onRefresh: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.trackTitle = trackTitle
        self.candidates = candidates
        self.isLoading = isLoading
        self.onSelect = onSelect
        self.onRefresh = onRefresh
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Switch Lyrics Version")
                        .font(.system(size: 15, weight: .semibold))
                    Text(trackTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button(action: onRefresh) {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.medium))
                }
                .disabled(isLoading)
                Button("Close", action: onDismiss)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(16)

            Divider().overlay(.white.opacity(0.1))

            if isLoading {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("Searching LRCLIB versions…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if candidates.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "text.badge.xmark")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("No alternate lyric versions found.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(candidates) { candidate in
                            candidateRow(candidate)
                        }
                    }
                    .padding(12)
                }
            }
        }
        .frame(width: 480, height: 390)
        .background(Color(red: 0.055, green: 0.055, blue: 0.06))
        .environment(\.colorScheme, .dark)
    }

    private func candidateRow(_ candidate: LyricsCandidate) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(candidate.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                    qualityBadge(candidate.quality)
                }
                Text("\(candidate.artist) · \(candidate.album)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("\(formatPlaybackTime(candidate.duration)) · \(candidate.lyrics.lines.count) lines")
                    .font(.system(size: 10.5, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.secondary.opacity(0.85))
            }
            Spacer(minLength: 8)
            Button("Apply") {
                onSelect(candidate)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 0.75)
        )
    }

    private func qualityBadge(_ quality: SyncQuality) -> some View {
        let (label, color): (String, Color) = switch quality {
        case .wordSynced: ("Word Synced", .green)
        case .lineInterpolated: ("Synced", .teal)
        case .unsynced: ("Plain", .orange)
        case .instrumental: ("Instrumental", .gray)
        }
        return Text(label)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.16)))
    }
}
