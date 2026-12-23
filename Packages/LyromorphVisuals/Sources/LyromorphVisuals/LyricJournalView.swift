import SwiftUI
import LyromorphCore

public struct LyricJournalView: View {
    public let quotes: [SavedLyricQuote]
    public let history: [ListeningHistoryEntry]
    public let currentTrackID: String?
    public let onSeek: (TimeInterval) -> Void
    public let onExportQuote: (SavedLyricQuote) -> Void
    public let onDeleteQuote: (String) -> Void
    public let onClearHistory: () -> Void
    public let onDismiss: () -> Void

    @State private var selectedTab: JournalTab = .quotes
    @State private var searchText = ""
    @State private var confirmClearHistory = false
    @State private var pendingDeleteQuoteID: String?

    public init(
        quotes: [SavedLyricQuote],
        history: [ListeningHistoryEntry],
        currentTrackID: String? = nil,
        onSeek: @escaping (TimeInterval) -> Void = { _ in },
        onExportQuote: @escaping (SavedLyricQuote) -> Void = { _ in },
        onDeleteQuote: @escaping (String) -> Void = { _ in },
        onClearHistory: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void = {}
    ) {
        self.quotes = quotes
        self.history = history
        self.currentTrackID = currentTrackID
        self.onSeek = onSeek
        self.onExportQuote = onExportQuote
        self.onDeleteQuote = onDeleteQuote
        self.onClearHistory = onClearHistory
        self.onDismiss = onDismiss
    }

    private var filteredQuotes: [SavedLyricQuote] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return quotes }
        return quotes.filter {
            $0.text.lowercased().contains(q) ||
                $0.trackTitle.lowercased().contains(q) ||
                $0.artist.lowercased().contains(q)
        }
    }

    private var filteredHistory: [ListeningHistoryEntry] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return history }
        return history.filter {
            $0.title.lowercased().contains(q) ||
                $0.artist.lowercased().contains(q) ||
                $0.album.lowercased().contains(q)
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Label("Journal", systemImage: "bookmark.fill")
                    .font(.system(size: 15, weight: .semibold))
                Picker("Section", selection: $selectedTab) {
                    Text("Saved Lines (\(quotes.count))").tag(JournalTab.quotes)
                    Text("History (\(history.count))").tag(JournalTab.history)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 280)
                Spacer()
                Button("Close", action: onDismiss)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(16)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search saved lines or tracks…", text: $searchText)
                    .textFieldStyle(.plain)
                    .accessibilityLabel("Search saved quotes and listening history")
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(.white.opacity(0.06)))
            .padding(.horizontal, 16)
            .padding(.bottom, 12)

            Divider().overlay(.white.opacity(0.1))

            if selectedTab == .quotes {
                quotesList
            } else {
                historyList
            }
        }
        .frame(width: 580, height: 480)
        .background(Color(red: 0.055, green: 0.055, blue: 0.06))
        .environment(\.colorScheme, .dark)
        .confirmationDialog("Clear listening history?", isPresented: $confirmClearHistory, titleVisibility: .visible) {
            Button("Clear History", role: .destructive, action: onClearHistory)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes all \(history.count) history entries. Saved lyric quotes are kept.")
        }
        .confirmationDialog("Delete saved quote?", isPresented: Binding(
            get: { pendingDeleteQuoteID != nil },
            set: { if !$0 { pendingDeleteQuoteID = nil } }
        ), titleVisibility: .visible) {
            Button("Delete Quote", role: .destructive) {
                if let id = pendingDeleteQuoteID {
                    onDeleteQuote(id)
                }
                pendingDeleteQuoteID = nil
            }
            Button("Cancel", role: .cancel) { pendingDeleteQuoteID = nil }
        }
    }

    @ViewBuilder
    private var quotesList: some View {
        if filteredQuotes.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "bookmark")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(.secondary)
                Text(quotes.isEmpty ? "No saved lines yet. Press ⌘B while playing to bookmark a line." : "No matches for \"\(searchText)\".")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(filteredQuotes) { quote in
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\"\(quote.text)\"")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("\(quote.trackTitle) — \(quote.artist) · \(formatPlaybackTime(quote.timestamp))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            HStack(spacing: 4) {
                                let isCurrent = currentTrackID == quote.trackID
                                Button {
                                    onSeek(quote.timestamp)
                                } label: {
                                    Image(systemName: "play.circle")
                                        .frame(width: 28, height: 28)
                                        .contentShape(Circle())
                                }
                                .disabled(!isCurrent)
                                .opacity(isCurrent ? 1 : 0.35)
                                .help(isCurrent ? "Jump to timestamp" : "Play this track to jump to timestamp")
                                .accessibilityLabel(isCurrent ? "Jump to timestamp" : "Jump to timestamp unavailable for inactive track")

                                Button {
                                    onExportQuote(quote)
                                } label: {
                                    Image(systemName: "square.and.arrow.up")
                                        .frame(width: 28, height: 28)
                                        .contentShape(Circle())
                                }
                                .help("Export as Lyric Card")
                                .accessibilityLabel("Export quote as card")

                                Divider().frame(height: 14).overlay(.white.opacity(0.14)).padding(.horizontal, 2)

                                Button(role: .destructive) {
                                    pendingDeleteQuoteID = quote.id
                                } label: {
                                    Image(systemName: "trash")
                                        .frame(width: 28, height: 28)
                                        .contentShape(Circle())
                                }
                                .help("Delete saved line")
                                .accessibilityLabel("Delete saved line")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.white.opacity(0.78))
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 10).fill(.white.opacity(0.05)))
                    }
                }
                .padding(14)
            }
        }
    }

    @ViewBuilder
    private var historyList: some View {
        VStack(spacing: 0) {
            if filteredHistory.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.secondary)
                    Text(history.isEmpty ? "No listening history recorded yet." : "No matches for \"\(searchText)\".")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(filteredHistory) { entry in
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.title)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .lineLimit(1)
                                    let subtitle = entry.album.isEmpty ? entry.artist : "\(entry.artist) · \(entry.album)"
                                    Text(subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text("\(entry.playCount)×")
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(.white.opacity(0.08)))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 9).fill(.white.opacity(0.045)))
                        }
                    }
                    .padding(14)
                }
                Divider().overlay(.white.opacity(0.1))
                HStack {
                    Spacer()
                    Button("Clear History", role: .destructive) { confirmClearHistory = true }
                        .controlSize(.small)
                }
                .padding(12)
            }
        }
    }
}

private enum JournalTab: Hashable {
    case quotes, history
}
