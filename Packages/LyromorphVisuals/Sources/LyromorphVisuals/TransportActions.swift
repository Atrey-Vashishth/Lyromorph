import Foundation

public struct TransportActions: Sendable {
    public var playPause: @Sendable () -> Void
    public var next: @Sendable () -> Void
    public var previous: @Sendable () -> Void
    public var seek: @Sendable (TimeInterval) -> Void
    public var toggleFavorite: @Sendable () -> Void

    public init(
        playPause: @escaping @Sendable () -> Void = {},
        next: @escaping @Sendable () -> Void = {},
        previous: @escaping @Sendable () -> Void = {},
        seek: @escaping @Sendable (TimeInterval) -> Void = { _ in },
        toggleFavorite: @escaping @Sendable () -> Void = {}
    ) {
        self.playPause = playPause
        self.next = next
        self.previous = previous
        self.seek = seek
        self.toggleFavorite = toggleFavorite
    }
}

public func formatPlaybackTime(_ value: TimeInterval) -> String {
    guard value.isFinite, let converted = Int(exactly: value.rounded(.down)) else { return "0:00" }
    let seconds = max(0, converted)
    return String(format: "%d:%02d", seconds / 60, seconds % 60)
}

public struct PlaybackScrubbing: Sendable {
    public private(set) var position: TimeInterval?
    public init() {}

    public mutating func update(_ position: TimeInterval) {
        self.position = position
    }

    public mutating func finish() -> TimeInterval? {
        defer { position = nil }
        return position
    }

    public mutating func reset() {
        position = nil
    }
}

public func completeScrubbing(_ scrubbing: inout PlaybackScrubbing, using seek: (TimeInterval) -> Void) {
    if let position = scrubbing.finish() {
        seek(position)
    }
}
