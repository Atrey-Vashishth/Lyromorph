import Foundation
import LyromorphCore

public struct AppleTTMLProvider: LyricsProvider {
    public let id = "apple-ttml"
    public let priority = 200
    private let secrets: any SecretsStore
    private let session: URLSession
    private let endpoint: URL

    public init(
        secrets: any SecretsStore = KeychainSecretsStore(),
        session: URLSession = URLSession(configuration: .ephemeral),
        endpoint: URL = URL(string: "https://amp-api.music.apple.com/v1/catalog/us/songs")!
    ) {
        self.secrets = secrets
        self.session = session
        self.endpoint = endpoint
    }

    public func lyrics(for track: TrackMetadata) async throws -> TimedTrackLyrics? {
        guard let token = await secrets.string(for: .mediaUserToken), !token.isEmpty else {
            throw HybridProviderError.unconfigured
        }
        let url = endpoint.appending(path: track.persistentID).appending(path: "lyrics")
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(token, forHTTPHeaderField: "Media-User-Token")
        request.timeoutInterval = 15
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw HybridProviderError.invalidResponse }
        if http.statusCode == 401 || http.statusCode == 403 { throw HybridProviderError.unauthorized }
        guard http.statusCode == 200 else { return nil }
        guard let text = String(data: data, encoding: .utf8) else { throw HybridProviderError.invalidResponse }
        return try TTMLParser.parse(text)
    }
}
