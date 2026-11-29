import Foundation
import LyromorphCore

public struct LLMEnrichmentProvider: EnrichmentProvider {
    public let id = "llm"
    private let secrets: any SecretsStore
    private let session: URLSession
    private let model: String

    public init(
        secrets: any SecretsStore = KeychainSecretsStore(),
        session: URLSession = .shared,
        model: String = "gpt-4o-mini"
    ) {
        self.secrets = secrets
        self.session = session
        self.model = model
    }

    public func enrich(track: TrackMetadata, lyrics: TimedTrackLyrics) async throws -> TrackEnrichment {
        guard let base = await secrets.string(for: .llmBaseURL), !base.isEmpty else {
            throw HybridProviderError.unconfigured
        }
        let endpoint = try Self.chatCompletionsEndpoint(base)
        let indexedLines = lyrics.lines.enumerated().map { "\($0.offset): \($0.element.text)" }.joined(separator: "\n")
        let payload: [String: Any] = [
            "model": model,
            "temperature": 0.2,
            "response_format": ["type": "json_object"],
            "messages": [
                [
                    "role": "system",
                    "content": "Return only JSON with a cues array. Each cue has lineIndex, optional wordIndex, optional emoji, optional landmark {name,latitude,longitude}. Use at most two emoji per line and only real landmarks with valid WGS84 coordinates."
                ],
                [
                    "role": "user",
                    "content": "Track: \(track.title)\nArtist: \(track.artist)\nLyric lines:\n\(indexedLines)"
                ]
            ]
        ]
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30
        if let key = await secrets.string(for: .llmAPIKey), !key.isEmpty {
            request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HybridProviderError.invalidResponse }
        if http.statusCode == 401 || http.statusCode == 403 { throw HybridProviderError.unauthorized }
        guard (200..<300).contains(http.statusCode) else { throw HybridProviderError.network(http.statusCode) }
        let cues = try Self.parseResponse(data, lyrics: lyrics)
        return TrackEnrichment(cues: cues, providerID: id)
    }

    public static func validatedEndpoint(_ value: String) throws -> URL {
        guard let url = URL(string: value), let scheme = url.scheme?.lowercased(), let host = url.host,
              url.user == nil, url.password == nil else {
            throw HybridProviderError.invalidEndpoint
        }
        if scheme == "https" { return url }
        if scheme == "http", ["localhost", "127.0.0.1", "::1"].contains(host.lowercased()) { return url }
        throw HybridProviderError.invalidEndpoint
    }

    public static func parseResponse(_ data: Data, lyrics: TimedTrackLyrics) throws -> [EnrichedCue] {
        let envelope = try JSONDecoder().decode(ChatCompletion.self, from: data)
        guard var content = envelope.choices.first?.message.content else { throw HybridProviderError.invalidResponse }
        if content.hasPrefix("```") {
            content = content.replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let contentData = content.data(using: .utf8) else { throw HybridProviderError.invalidResponse }
        let payload = try JSONDecoder().decode(CuePayload.self, from: contentData)
        var emojiCounts: [Int: Int] = [:]
        var cues: [EnrichedCue] = []
        for cue in payload.cues {
            guard lyrics.lines.indices.contains(cue.lineIndex) else { continue }
            if let wordIndex = cue.wordIndex,
               !lyrics.lines[cue.lineIndex].words.indices.contains(wordIndex) { continue }
            var mappedLandmark: LandmarkCue?
            if let landmark = cue.landmark {
                let coordinate = LandmarkCoordinate(latitude: landmark.latitude, longitude: landmark.longitude)
                guard coordinate.isValid else { throw HybridProviderError.invalidResponse }
                mappedLandmark = LandmarkCue(name: landmark.name, coordinate: coordinate)
            }
            var mappedEmoji: String?
            if let emoji = cue.emoji, !emoji.isEmpty {
                let count = emojiCounts[cue.lineIndex, default: 0]
                if count < 2 {
                    mappedEmoji = emoji
                    emojiCounts[cue.lineIndex] = count + 1
                }
            }
            if mappedEmoji != nil || mappedLandmark != nil {
                cues.append(EnrichedCue(
                    lineIndex: cue.lineIndex,
                    wordIndex: cue.wordIndex,
                    emoji: mappedEmoji,
                    landmark: mappedLandmark
                ))
            }
        }
        return cues
    }

    private static func chatCompletionsEndpoint(_ base: String) throws -> URL {
        let url = try validatedEndpoint(base)
        if url.path.hasSuffix("/v1") { return url.appending(path: "chat/completions") }
        return url.appending(path: "/v1/chat/completions")
    }
}

private struct ChatCompletion: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable { var content: String }
        var message: Message
    }
    var choices: [Choice]
}

private struct CuePayload: Decodable {
    struct Cue: Decodable {
        struct Landmark: Decodable {
            var name: String
            var latitude: Double
            var longitude: Double
        }
        var lineIndex: Int
        var wordIndex: Int?
        var emoji: String?
        var landmark: Landmark?
    }
    var cues: [Cue]
}
