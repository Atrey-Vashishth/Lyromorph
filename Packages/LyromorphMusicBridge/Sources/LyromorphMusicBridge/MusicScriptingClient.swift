import AppKit
import CoreServices
import Foundation
import LyromorphCore
import ScriptingBridge

public enum PermissionStatus: String, Codable, Sendable {
    case unknown
    case notDetermined
    case granted
    case denied
}

public enum MusicBridgeError: Error, Equatable, Sendable {
    case musicNotRunning
    case automationDenied
    case unavailable
}

public protocol MusicScripting: Sendable {
    func playerPosition() async throws -> TimeInterval
    func playerState() async throws -> PlaybackState
    func currentTrack() async throws -> TrackMetadata?
    func artworkData() async throws -> Data?
    func permissionStatus() async -> PermissionStatus
    func requestPermission() async -> PermissionStatus
    func playPause() async throws
    func nextTrack() async throws
    func previousTrack() async throws
    func seek(to seconds: TimeInterval) async throws
    func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws
    func soundVolume() async throws -> Int
    func setSoundVolume(_ volume: Int) async throws
    func pause() async throws
}

public extension MusicScripting {
    func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws {
        throw MusicBridgeError.unavailable
    }

    func soundVolume() async throws -> Int {
        throw MusicBridgeError.unavailable
    }

    func setSoundVolume(_ volume: Int) async throws {
        throw MusicBridgeError.unavailable
    }

    func pause() async throws {
        throw MusicBridgeError.unavailable
    }
}

internal final class ScriptingErrorDelegate: NSObject, SBApplicationDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var capturedError: Error?

    func reset() {
        lock.lock()
        capturedError = nil
        lock.unlock()
    }

    func takeError() -> Error? {
        lock.lock()
        defer { lock.unlock() }
        let error = capturedError
        capturedError = nil
        return error
    }

    func eventDidFail(_ event: UnsafePointer<AppleEvent>, withError error: Error) -> Any? {
        lock.lock()
        capturedError = error
        lock.unlock()
        return nil
    }
}

public actor MusicScriptingClient: MusicScripting {
    public static let musicBundleIdentifier = "com.apple.Music"

    private let errorDelegate = ScriptingErrorDelegate()
    private var cachedArtwork: [String: Data] = [:]
    private var artworkLRU: [String] = []
    private let artworkCacheLimit = 25
    private var lastPermissionStatus: PermissionStatus = .unknown

    public init() {}

    public func permissionStatus() async -> PermissionStatus {
        permissionStatus(askIfNeeded: false)
    }

    public func requestPermission() async -> PermissionStatus {
        permissionStatus(askIfNeeded: true)
    }

    private func permissionStatus(askIfNeeded: Bool) -> PermissionStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: Self.musicBundleIdentifier)
        guard var descriptor = target.aeDesc?.pointee else { return .unknown }
        let status = AEDeterminePermissionToAutomateTarget(
            &descriptor,
            typeWildCard,
            typeWildCard,
            askIfNeeded
        )
        let mapped: PermissionStatus
        switch status {
        case noErr: mapped = .granted
        case OSStatus(-1744): mapped = .notDetermined
        case OSStatus(-1743): mapped = .denied
        default: mapped = .unknown
        }
        lastPermissionStatus = mapped
        return mapped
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
            switch UInt32(raw) {
            case 0x6B505350: return .playing
            case 0x6B505370: return .paused
            default: return .stopped
            }
        }
    }

    public func currentTrack() async throws -> TrackMetadata? {
        try withPermission {
            let app = try runningApplication()
            guard let object = app.value(forKey: "currentTrack") as? SBObject else { return nil }
            let rawID = string(object.value(forKey: "persistentID"))?.trimmingCharacters(in: .whitespacesAndNewlines)
            let rawTitle = string(object.value(forKey: "name"))?.trimmingCharacters(in: .whitespacesAndNewlines)
            let hasID = rawID.map { !$0.isEmpty } ?? false
            let hasTitle = rawTitle.map { !$0.isEmpty } ?? false
            guard hasID || hasTitle else { return nil }

            let title = hasTitle ? rawTitle! : "Unknown Track"
            let artist = string(object.value(forKey: "artist"))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Unknown Artist"
            let album = string(object.value(forKey: "album"))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Unknown Album"
            let id = hasID ? rawID! : "fallback:\(title)|\(artist)|\(album)"
            var track = TrackMetadata(
                persistentID: id,
                title: title,
                artist: artist.isEmpty ? "Unknown Artist" : artist,
                album: album.isEmpty ? "Unknown Album" : album,
                duration: number(object.value(forKey: "duration")) ?? 0,
                artworkData: cachedArtwork[id],
                isFavorited: boolean(object.value(forKey: "favorited"))
            )
            if track.artworkData == nil, let data = loadArtwork(from: object) {
                cacheArtwork(data, for: id)
                track.artworkData = data
            }
            return track
        }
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

    public func setFavorited(_ favorited: Bool, forTrackID trackID: String) async throws {
        try withPermission {
            let app = try runningApplication()
            guard let object = app.value(forKey: "currentTrack") as? SBObject,
                  string(object.value(forKey: "persistentID")) == trackID else {
                throw MusicBridgeError.unavailable
            }
            object.setValue(favorited, forKey: "favorited")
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

    private func runningApplication() throws -> SBApplication {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: Self.musicBundleIdentifier).isEmpty else {
            throw MusicBridgeError.musicNotRunning
        }
        guard let app = SBApplication(bundleIdentifier: Self.musicBundleIdentifier) else {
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
                lastPermissionStatus = .denied
                throw MusicBridgeError.automationDenied
            }
            lastPermissionStatus = .granted
            return result
        } catch let error as NSError where error.code == -1743 {
            lastPermissionStatus = .denied
            throw MusicBridgeError.automationDenied
        }
    }

    private func loadArtwork(from track: SBObject) -> Data? {
        guard let artworks = track.value(forKey: "artworks") as? SBElementArray,
              artworks.count > 0,
              let artwork = artworks.object(at: 0) as? SBObject else { return nil }
        let rawDataValue = artwork.value(forKey: "rawData")
        let dataValue = artwork.value(forKey: "data")
        return Self.extractArtworkData(rawDataValue: rawDataValue, dataValue: dataValue)
    }

    internal static func extractArtworkData(rawDataValue: Any?, dataValue: Any?) -> Data? {
        if let bytes = decodeImageData(from: rawDataValue) {
            return bytes
        }
        return decodeImageData(from: dataValue)
    }

    private static func decodeImageData(from value: Any?) -> Data? {
        let unwrapped: Any?
        if let sb = value as? SBObject {
            unwrapped = sb.get()
        } else {
            unwrapped = value
        }
        guard let unwrapped else { return nil }
        if let data = unwrapped as? Data, !data.isEmpty, NSImage(data: data) != nil {
            return data
        }
        if let descriptor = unwrapped as? NSAppleEventDescriptor {
            let data = descriptor.data
            if !data.isEmpty, NSImage(data: data) != nil {
                return data
            }
        }
        if let image = unwrapped as? NSImage {
            if let tiff = image.tiffRepresentation {
                if let rep = NSBitmapImageRep(data: tiff) {
                    if let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]),
                       !jpeg.isEmpty {
                        return jpeg
                    }
                    if let png = rep.representation(using: .png, properties: [:]), !png.isEmpty {
                        return png
                    }
                }
                if !tiff.isEmpty {
                    return tiff
                }
            }
        }
        return nil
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

    private func boolean(_ value: Any?) -> Bool {
        switch value {
        case let value as Bool: value
        case let value as NSNumber: value.boolValue
        default: false
        }
    }
}
