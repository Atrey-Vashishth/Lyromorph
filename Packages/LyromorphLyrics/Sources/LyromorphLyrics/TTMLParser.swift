import Foundation
import LyromorphCore

public enum TTMLParser {
    public static func parse(_ text: String, providerID: String = "apple-ttml") throws -> TimedTrackLyrics {
        let delegate = TTMLDelegate()
        guard let parser = XMLParser(data: Data(text.utf8)) as XMLParser? else {
            throw HybridProviderError.invalidResponse
        }
        parser.delegate = delegate
        guard parser.parse(), !delegate.lines.isEmpty else { throw HybridProviderError.invalidResponse }
        return TimedTrackLyrics(lines: delegate.lines, quality: .wordSynced, providerID: providerID)
    }
}

private final class TTMLDelegate: NSObject, XMLParserDelegate {
    var lines: [TimedLine] = []
    private var lineStart: TimeInterval = 0
    private var lineEnd: TimeInterval?
    private var lineWords: [TimedWord] = []
    private var wordStart: TimeInterval?
    private var wordEnd: TimeInterval?
    private var characters = ""

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        let element = elementName.split(separator: ":").last.map(String.init) ?? elementName
        switch element {
        case "p":
            lineStart = time(attributeDict["begin"]) ?? 0
            lineEnd = time(attributeDict["end"])
            lineWords = []
        case "span":
            wordStart = time(attributeDict["begin"])
            wordEnd = time(attributeDict["end"])
            characters = ""
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        characters += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let element = elementName.split(separator: ":").last.map(String.init) ?? elementName
        switch element {
        case "span":
            guard let start = wordStart else { return }
            let text = characters.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }
            let end = wordEnd ?? start + max(0.2, Double(text.count) * 0.08)
            lineWords.append(TimedWord(text: text, start: start, end: end))
            characters = ""
            wordStart = nil
            wordEnd = nil
        case "p":
            guard !lineWords.isEmpty else { return }
            lines.append(TimedLine(words: lineWords, start: lineStart, end: lineEnd))
            lineWords = []
            lineEnd = nil
        default:
            break
        }
    }

    private func time(_ value: String?) -> TimeInterval? {
        guard let value else { return nil }
        if value.hasSuffix("s"), let seconds = Double(value.dropLast()) { return seconds }
        let parts = value.split(separator: ":")
        guard let last = parts.last, let seconds = Double(last) else { return nil }
        if parts.count == 2, let minutes = Double(parts[0]) { return minutes * 60 + seconds }
        if parts.count == 3, let hours = Double(parts[0]), let minutes = Double(parts[1]) {
            return hours * 3_600 + minutes * 60 + seconds
        }
        return nil
    }
}
