import Foundation
import LyromorphCore

public enum LRCParser {
    public static func parse(
        _ text: String,
        track: TrackMetadata? = nil,
        providerID: String = "lrc"
    ) -> TimedTrackLyrics {
        let rawLines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        if rawLines.allSatisfy({ $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return TimedTrackLyrics(lines: [], quality: .instrumental, providerID: providerID)
        }
        if rawLines.contains(where: { $0.range(of: "instrumental", options: .caseInsensitive) != nil && $0.contains("[") }) {
            return TimedTrackLyrics(lines: [], quality: .instrumental, providerID: providerID)
        }

        var enhancedLines: [(words: [TimedWord], start: TimeInterval)] = []
        var standardLines: [(text: String, start: TimeInterval)] = []
        var plainLines: [String] = []

        for rawLine in rawLines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let starts = lineTimestamps(in: trimmed)
            guard !starts.isEmpty else {
                if !isMetadata(trimmed) { plainLines.append(trimmed) }
                continue
            }
            let remainder = removeLineTimestampPrefixes(from: trimmed)
            if remainder.contains("<") {
                for start in starts {
                    let words = enhancedWords(in: remainder, fallbackStart: start)
                    if !words.isEmpty { enhancedLines.append((words, start)) }
                }
            } else {
                for start in starts where !remainder.isEmpty {
                    standardLines.append((remainder, start))
                }
            }
        }

        if !enhancedLines.isEmpty {
            enhancedLines.sort { $0.start < $1.start }
            var lines: [TimedLine] = []
            for index in enhancedLines.indices {
                var words = enhancedLines[index].words
                let nextStart = index + 1 < enhancedLines.count ? enhancedLines[index + 1].start : nil
                if let last = words.last {
                    let end = nextStart ?? max(last.end, last.start + max(0.5, Double(last.text.count) * 0.08))
                    words[words.count - 1] = TimedWord(text: last.text, start: last.start, end: end)
                }
                lines.append(TimedLine(words: words, start: enhancedLines[index].start, end: nextStart))
            }
            return TimedTrackLyrics(lines: lines, quality: .wordSynced, providerID: providerID)
        }

        if !standardLines.isEmpty {
            standardLines.sort { $0.start < $1.start }
            var lines: [TimedLine] = []
            for index in standardLines.indices {
                let item = standardLines[index]
                let nextStart = index + 1 < standardLines.count ? standardLines[index + 1].start : nil
                let estimatedEnd = item.start + max(2, Double(item.text.count) * 0.11)
                var end = nextStart ?? min(track?.duration ?? estimatedEnd, estimatedEnd)
                if end <= item.start { end = item.start + 0.1 }
                let words = WordTimingInterpolator.interpolate(text: item.text, start: item.start, end: end)
                lines.append(TimedLine(words: words, start: item.start, end: end))
            }
            return TimedTrackLyrics(lines: lines, quality: .lineInterpolated, providerID: providerID)
        }

        let lines = plainLines.map { text in
            TimedLine(words: [TimedWord(text: text, start: 0, end: 0)], start: 0, end: 0)
        }
        return TimedTrackLyrics(lines: lines, quality: .unsynced, providerID: providerID)
    }

    private static func lineTimestamps(in line: String) -> [TimeInterval] {
        var rest = Substring(line)
        var values: [TimeInterval] = []
        while rest.first == "[", let close = rest.firstIndex(of: "]") {
            let content = rest.dropFirst().prefix(upTo: close)
            guard let value = timestamp(String(content)) else { break }
            values.append(value)
            rest = rest[rest.index(after: close)...]
        }
        return values
    }

    private static func removeLineTimestampPrefixes(from line: String) -> String {
        var rest = Substring(line)
        while rest.first == "[", let close = rest.firstIndex(of: "]") {
            let content = rest.dropFirst().prefix(upTo: close)
            guard timestamp(String(content)) != nil else { break }
            rest = rest[rest.index(after: close)...]
        }
        return rest.trimmingCharacters(in: .whitespaces)
    }

    private static func enhancedWords(in line: String, fallbackStart: TimeInterval) -> [TimedWord] {
        let pattern = #"<(\d{1,3}:\d{2}(?:\.\d{1,3})?)>([^<]*)"# 
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(line.startIndex..., in: line)
        let matches = regex.matches(in: line, range: range)
        var words: [TimedWord] = []
        for (index, match) in matches.enumerated() {
            guard let timeRange = Range(match.range(at: 1), in: line),
                  let textRange = Range(match.range(at: 2), in: line),
                  let start = timestamp(String(line[timeRange])) else { continue }
            let text = String(line[textRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            var end = start + max(0.2, Double(text.count) * 0.08)
            if index + 1 < matches.count,
               let nextRange = Range(matches[index + 1].range(at: 1), in: line),
               let nextStart = timestamp(String(line[nextRange])) {
                end = nextStart
            }
            words.append(TimedWord(text: text, start: start, end: end))
        }
        if words.isEmpty, !line.isEmpty {
            return [TimedWord(text: line, start: fallbackStart, end: fallbackStart + 1)]
        }
        return words
    }

    private static func timestamp(_ value: String) -> TimeInterval? {
        let parts = value.split(separator: ":")
        guard parts.count == 2, let minutes = Double(parts[0]), let seconds = Double(parts[1]),
              minutes.isFinite, seconds.isFinite, minutes >= 0, seconds >= 0 else { return nil }
        return minutes * 60 + seconds
    }

    private static func isMetadata(_ line: String) -> Bool {
        guard line.hasPrefix("["), let close = line.firstIndex(of: "]") else { return false }
        let content = line.dropFirst().prefix(upTo: close)
        return content.contains(":") && timestamp(String(content)) == nil
    }
}

public enum WordTimingInterpolator {
    public static func interpolate(text: String, start: TimeInterval, end: TimeInterval) -> [TimedWord] {
        let tokens = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !tokens.isEmpty else { return [] }
        let weights = tokens.map(weight)
        let totalWeight = weights.reduce(0, +)
        let available = max(0.05, end - start)
        let trailingHold = min(0.8, available * 0.15)
        let nominal = totalWeight * 0.085 + trailingHold
        let vocalSpan = min(available, nominal)
        let allocatable = max(0.025, vocalSpan - trailingHold)
        var cursor = start
        var result: [TimedWord] = []
        for (index, token) in tokens.enumerated() {
            let isLast = index == tokens.count - 1
            var duration = allocatable * weights[index] / totalWeight
            if isLast { duration += trailingHold }
            let wordEnd = index == tokens.count - 1 ? start + vocalSpan : cursor + duration
            result.append(TimedWord(text: token, start: cursor, end: max(cursor, wordEnd)))
            cursor = wordEnd
        }
        return result
    }

    private static func weight(for token: String) -> Double {
        let letters = token.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        let syllables = SyllableEstimator.count(in: token)
        var value = Double(max(1, letters.count)) + Double(syllables) * 0.65
        if token.contains(",") { value += 1.2 }
        if token.contains(".") || token.contains("!") || token.contains("?") { value += 1.8 }
        return value
    }
}

enum SyllableEstimator {
    static func count(in word: String) -> Int {
        var value = word.lowercased().unicodeScalars.filter { CharacterSet.letters.contains($0) }.map(String.init).joined()
        if value.count > 2, value.hasSuffix("e"), !value.hasSuffix("le") { value.removeLast() }
        let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y"]
        var groups = 0
        var previousWasVowel = false
        for character in value {
            let isVowel = vowels.contains(character)
            if isVowel && !previousWasVowel { groups += 1 }
            previousWasVowel = isVowel
        }
        return max(1, groups)
    }
}
