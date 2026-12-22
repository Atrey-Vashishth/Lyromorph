import AppKit
import Foundation
import LyromorphCore

public struct MusicPlayerEvent: Sendable {
    public var track: TrackMetadata?
    public var state: PlaybackState
    public var position: TimeInterval?

    public init(track: TrackMetadata?, state: PlaybackState, position: TimeInterval? = nil) {
        self.track = track
        self.state = state
        self.position = position
    }
}

public final class MusicNotificationObserver: @unchecked Sendable {
    public static let playerInfoNotification = Notification.Name("com.apple.Music.playerInfo")
    public static let spotifyPlayerInfoNotification = Notification.Name("com.spotify.client.PlaybackStateChanged")

    public let events: AsyncStream<MusicPlayerEvent>
    private let continuation: AsyncStream<MusicPlayerEvent>.Continuation
    private var tokens: [NSObjectProtocol] = []

    public init(center: DistributedNotificationCenter = .default()) {
        let stream = AsyncStream<MusicPlayerEvent>.makeStream(bufferingPolicy: .bufferingNewest(8))
        self.events = stream.stream
        self.continuation = stream.continuation

        tokens.append(center.addObserver(
            forName: Self.playerInfoNotification,
            object: nil,
            queue: nil
        ) { [continuation] notification in
            guard let event = Self.parse(userInfo: notification.userInfo ?? [:]) else { return }
            continuation.yield(event)
        })

        tokens.append(center.addObserver(
            forName: Self.spotifyPlayerInfoNotification,
            object: nil,
            queue: nil
        ) { [continuation] notification in
            guard let event = Self.parseSpotify(userInfo: notification.userInfo ?? [:]) else { return }
            continuation.yield(event)
        })

        tokens.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: nil
        ) { [continuation] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.bundleIdentifier == "com.apple.Music" || app.bundleIdentifier == "com.spotify.client" else { return }
            continuation.yield(MusicPlayerEvent(track: nil, state: .stopped, position: 0))
        })
    }

    deinit {
        tokens.forEach { token in
            DistributedNotificationCenter.default().removeObserver(token)
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
        continuation.finish()
    }

    public static func parse(userInfo: [AnyHashable: Any]) -> MusicPlayerEvent? {
        guard let stateString = stringValue(userInfo["Player State"]),
              let state = playbackState(from: stateString) else { return nil }

        if state == .stopped {
            return MusicPlayerEvent(track: nil, state: .stopped, position: 0)
        }

        guard let title = stringValue(userInfo["Name"]), !title.isEmpty else { return nil }
        let artist = stringValue(userInfo["Artist"]) ?? "Unknown Artist"
        let album = stringValue(userInfo["Album"]) ?? "Unknown Album"
        let persistentID = stringValue(userInfo["PersistentID"])
            ?? stringValue(userInfo["Persistent ID"])
            ?? stringValue(userInfo["Track Persistent ID"])
            ?? stringValue(userInfo["Store URL"])
            ?? stringValue(userInfo["Track ID"])
            ?? "\(title)|\(artist)|\(album)"

        let milliseconds = numberValue(userInfo["Total Time"]) ?? 0
        let track = TrackMetadata(
            persistentID: persistentID,
            title: title,
            artist: artist,
            album: album,
            duration: max(0, milliseconds / 1_000)
        )
        return MusicPlayerEvent(
            track: track,
            state: state,
            position: numberValue(userInfo["Player Position"])
        )
    }

    public static func parseSpotify(userInfo: [AnyHashable: Any]) -> MusicPlayerEvent? {
        guard let stateString = stringValue(userInfo["Player State"]),
              let state = playbackState(from: stateString) else { return nil }
        if state == .stopped {
            return MusicPlayerEvent(track: nil, state: .stopped, position: 0)
        }
        guard let title = stringValue(userInfo["Name"]), !title.isEmpty else { return nil }
        let artist = stringValue(userInfo["Artist"]) ?? "Unknown Artist"
        let album = stringValue(userInfo["Album"]) ?? "Unknown Album"
        let trackID = stringValue(userInfo["Track ID"]) ?? "\(title)|\(artist)|\(album)"
        let rawDuration = numberValue(userInfo["Duration"]) ?? 0
        let duration = SpotifyScriptingClient.normalizeDurationSeconds(rawDuration)
        let track = TrackMetadata(
            persistentID: trackID,
            title: title,
            artist: artist,
            album: album,
            duration: duration
        )
        return MusicPlayerEvent(
            track: track,
            state: state,
            position: numberValue(userInfo["Playback Position"])
        )
    }

    private static func playbackState(from string: String) -> PlaybackState? {
        switch string.lowercased() {
        case "playing": .playing
        case "paused": .paused
        case "stopped": .stopped
        default: nil
        }
    }

    private static func stringValue(_ value: Any?) -> String? {
        switch value {
        case let value as String: value
        case let value as NSString: value as String
        case let value as NSNumber: value.stringValue
        default: nil
        }
    }

    private static func numberValue(_ value: Any?) -> TimeInterval? {
        switch value {
        case let value as Double: value
        case let value as Float: TimeInterval(value)
        case let value as Int: TimeInterval(value)
        case let value as NSNumber: value.doubleValue
        case let value as String: TimeInterval(value)
        default: nil
        }
    }
}
