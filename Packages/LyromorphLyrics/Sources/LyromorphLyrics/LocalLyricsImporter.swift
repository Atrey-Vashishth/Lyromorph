import Foundation
import LyromorphCore

public enum LocalLyricsImportError: Error, Equatable, LocalizedError, Sendable {
    case unsupportedFormat(String)
    case emptyContent
    case unparseable(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext):
            return ext.isEmpty
                ? "Unsupported lyrics file format. Choose an .lrc or .ttml file."
                : "Unsupported lyrics format '.\(ext)'. Choose an .lrc or .ttml file."
        case .emptyContent:
            return "The selected lyrics file is empty."
        case .unparseable(let reason):
            return "Could not parse lyrics file: \(reason)"
        }
    }
}

public enum LocalLyricsImporter {
    public static let providerID = "user-imported"
    public static let supportedExtensions: Set<String> = ["lrc", "ttml"]

    public static func importFile(at url: URL, track: TrackMetadata? = nil) throws -> TimedTrackLyrics {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }
        let data = try Data(contentsOf: url)
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .unicode) else {
            throw LocalLyricsImportError.unparseable("File is not valid UTF-8 text.")
        }
        return try importText(text, fileExtension: url.pathExtension, track: track)
    }

    public static func importText(
        _ text: String,
        fileExtension: String,
        track: TrackMetadata? = nil
    ) throws -> TimedTrackLyrics {
        let ext = fileExtension.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard supportedExtensions.contains(ext) else {
            throw LocalLyricsImportError.unsupportedFormat(ext)
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw LocalLyricsImportError.emptyContent
        }

        switch ext {
        case "lrc":
            let parsed = LRCParser.parse(trimmed, track: track, providerID: providerID)
            guard !parsed.lines.isEmpty || parsed.quality == .instrumental else {
                throw LocalLyricsImportError.unparseable("No lyric lines found.")
            }
            return parsed
        case "ttml":
            do {
                return try TTMLParser.parse(trimmed, providerID: providerID)
            } catch {
                throw LocalLyricsImportError.unparseable("Invalid TTML XML structure.")
            }
        default:
            throw LocalLyricsImportError.unsupportedFormat(ext)
        }
    }
}
