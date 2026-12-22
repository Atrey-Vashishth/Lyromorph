import Foundation
import LyromorphCore

@MainActor
final class LyricJournalStore {
    private static let maxQuotes = 500
    private static let maxHistory = 300

    private let fileURL: URL?
    private(set) var snapshot: JournalSnapshot

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL
        if let fileURL,
           let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(JournalSnapshot.self, from: data) {
            self.snapshot = decoded
        } else {
            self.snapshot = JournalSnapshot()
        }
    }

    static func defaultURL() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appending(path: "Lyromorph/journal.json")
    }

    func addQuote(_ quote: SavedLyricQuote) {
        let duplicate = snapshot.quotes.contains {
            $0.trackID == quote.trackID && $0.text == quote.text
        }
        guard !duplicate else { return }
        snapshot.quotes.insert(quote, at: 0)
        if snapshot.quotes.count > Self.maxQuotes {
            snapshot.quotes = Array(snapshot.quotes.prefix(Self.maxQuotes))
        }
        save()
    }

    func deleteQuote(id: String) {
        snapshot.quotes.removeAll { $0.id == id }
        save()
    }

    func recordTrack(_ track: TrackMetadata) {
        if let index = snapshot.history.firstIndex(where: { $0.trackID == track.persistentID }) {
            var entry = snapshot.history.remove(at: index)
            entry.playCount += 1
            entry.lastPlayedAt = Date()
            entry.title = track.title
            entry.artist = track.artist
            entry.album = track.album
            snapshot.history.insert(entry, at: 0)
        } else {
            snapshot.history.insert(
                ListeningHistoryEntry(
                    trackID: track.persistentID,
                    title: track.title,
                    artist: track.artist,
                    album: track.album
                ),
                at: 0
            )
            if snapshot.history.count > Self.maxHistory {
                snapshot.history = Array(snapshot.history.prefix(Self.maxHistory))
            }
        }
        save()
    }

    func clearHistory() {
        snapshot.history.removeAll()
        save()
    }

    private func save() {
        guard let fileURL else { return }
        let directory = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
