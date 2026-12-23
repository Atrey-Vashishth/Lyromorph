import AppKit
import CoreServices
import Foundation
import LyromorphCore
import ScriptingBridge

public actor SpotifyScriptingClient: MusicScripting {
    public static let spotifyBundleIdentifier = "com.spotify.client"
    private static let maximumArtworkBytes = 8 * 1024 * 1024
    private static let artworkTimeout: TimeInterval = 8

    private let session: URLSession
    private let errorDelegate = ScriptingErrorDelegate()
    private var cachedArtwork: [String: Data] = [:]
    private var artworkLRU: [String] = []
    private let artworkCacheLimit = 25

    public init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
    }

    public func permissionStatus() async -> PermissionStatus {
        permissionStatus(askIfNeeded: false)
    }

    public func requestPermission() async -> PermissionStatus {
        permissionStatus(askIfNeeded: true)
    }

    private func permissionStatus(askIfNeeded: Bool) -> PermissionStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: Self.spotifyBundleIdentifier)
        guard var descriptor = target.aeDesc?.pointee else { return .unknown }
        let status = AEDeterminePermissionToAutomateTarget(
            &descriptor,
            typeWildCard,
            typeWildCard,
            askIfNeeded
        )
        switch status {
        case noErr: return .granted
        case OSStatus(-1744): return .notDetermined
        case OSStatus(-1743): return .denied
        default: return .unknown
        }
    }

    public func playerPosition() async throws -> TimeInterval {
        try withPermission {
            let app = try runningApplication()
            return number(app.value(forKey: "playerPosition")) ?? 0
        }
    }

    public func playerState() async throws -> PlaybackState {
        try withPermission {
            let app = try runningApplication()
            guard let raw = number(app.value(forKey: "playerState")) else { return .stopped }
            return Self.parseSpotifyState(UInt32(raw))
        }
    }

    public func currentTrack() async throws -> TrackMetadata? {
        let snapshot: (track: TrackMetadata, artworkURLString: String?)? = try withPermission {
            let app = try runningApplication()
            guard let object = app.value(forKey: "currentTrack") as? SBObject else { return nil }
            let rawID = string(object.value(forKey: "id"))?.trimmingCharacters(in: .whitespacesAndNewlines)
            let rawTitle = string(object.value(forKey: "name"))?.trimmingCharacters(in: .whitespacesAndNewlines)
            let hasID = rawID.map { !$0.isEmpty } ?? false
            let hasTitle = rawTitle.map { !$0.isEmpty } ?? false
            guard hasID || hasTitle else { return nil }

            let title = hasTitle ? rawTitle! : "Unknown Track"
            let rawArtist = string(object.value(forKey: "artist"))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let rawAlbum = string(object.value(forKey: "album"))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let artist = rawArtist.isEmpty ? "Unknown Artist" : rawArtist
            let album = rawAlbum.isEmpty ? "Unknown Album" : rawAlbum
            let id = hasID ? rawID! : "fallback:\(title)|\(artist)|\(album)"
            let rawDuration = number(object.value(forKey: "duration")) ?? 0
            let artworkURLString = string(object.value(forKey: "artworkUrl"))
            let track = TrackMetadata(
                persistentID: id,
                title: title,
                artist: artist,
                album: album,
                duration: Self.normalizeDurationSeconds(rawDuration),
                artworkData: cachedArtwork[id],
                isFavorited: false
            )
            return (track, artworkURLString)
        }
        guard var track = snapshot?.track else { return nil }
        if track.artworkData == nil,
           let urlString = snapshot?.artworkURLString,
           let data = await downloadArtwork(from: urlString) {
            cacheArtwork(data, for: track.persistentID)
            track.artworkData = data
        }
        return track
    }

    public func artworkData() async throws -> Data? {
        try await currentTrack()?.artworkData
    }

    public func playPause() async throws {
        try withPermission {
            _ = try runningApplication().perform(NSSelectorFromString("playpause"))
        }
    }

    public func nextTrack() async throws {
        try withPermission {
            _ = try runningApplication().perform(NSSelectorFromString("nextTrack"))
        }
    }

    public func previousTrack() async throws {
        try withPermission {
            _ = try runningApplication().perform(NSSelectorFromString("previousTrack"))
        }
    }

    public func seek(to seconds: TimeInterval) async throws {
        try withPermission {
            try runningApplication().setValue(max(0, seconds), forKey: "playerPosition")
        }
    }

    public func soundVolume() async throws -> Int {
        try withPermission {
            let app = try runningApplication()
            guard let value = number(app.value(forKey: "soundVolume")) else {
                throw MusicBridgeError.unavailable
            }
            return min(100, max(0, Int(value.rounded())))
        }
    }

    public func setSoundVolume(_ volume: Int) async throws {
        try withPermission {
            let clamped = min(100, max(0, volume))
            try runningApplication().setValue(clamped, forKey: "soundVolume")
        }
    }

    public func pause() async throws {
        try withPermission {
            _ = try runningApplication().perform(NSSelectorFromString("pause"))
        }
    }

    internal static func parseSpotifyState(_ code: UInt32) -> PlaybackState {
        switch code {
        case 0x6B505350: .playing // 'kPSP'
        case 0x6B505370: .paused  // 'kPSp'
        default: .stopped
        }
    }

    internal static func normalizeDurationSeconds(_ rawDuration: TimeInterval) -> TimeInterval {
        guard rawDuration.isFinite, rawDuration > 0 else { return 0 }
        // Spotify AppleScript returns duration in milliseconds.
        return rawDuration > 1_000 ? rawDuration / 1_000.0 : rawDuration
    }

    private func downloadArtwork(from urlString: String) async -> Data? {
        guard let url = URL(string: urlString),
              url.scheme?.lowercased() == "https",
              url.host != nil else {
            return nil
        }
        let request = URLRequest(url: url, timeoutInterval: Self.artworkTimeout)
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              !data.isEmpty,
              data.count <= Self.maximumArtworkBytes,
              NSImage(data: data) != nil else {
            return nil
        }
        return data
    }

    private func cacheArtwork(_ data: Data, for id: String) {
        cachedArtwork[id] = data
        artworkLRU.removeAll { $0 == id }
        artworkLRU.append(id)
        if artworkLRU.count > artworkCacheLimit, let evicted = artworkLRU.first {
            artworkLRU.removeFirst()
            cachedArtwork.removeValue(forKey: evicted)
        }
    }

    private func runningApplication() throws -> SBApplication {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyBundleIdentifier).isEmpty else {
            throw MusicBridgeError.musicNotRunning
        }
        guard let app = SBApplication(bundleIdentifier: Self.spotifyBundleIdentifier) else {
            throw MusicBridgeError.unavailable
        }
        app.delegate = errorDelegate
        return app
    }

    private func withPermission<T>(_ operation: () throws -> T) throws -> T {
        errorDelegate.reset()
        do {
            let result = try operation()
            if let error = errorDelegate.takeError() as NSError?, error.code == -1743 {
                throw MusicBridgeError.automationDenied
            }
            return result
        } catch let error as NSError where error.code == -1743 {
            throw MusicBridgeError.automationDenied
        }
    }

    private func string(_ value: Any?) -> String? {
        switch value {
        case let value as String: value
        case let value as NSString: value as String
        case let value as NSNumber: value.stringValue
        default: nil
        }
    }

    private func number(_ value: Any?) -> TimeInterval? {
        switch value {
        case let value as Double: value
        case let value as NSNumber: value.doubleValue
        case let value as Int: TimeInterval(value)
        default: nil
        }
    }
}
