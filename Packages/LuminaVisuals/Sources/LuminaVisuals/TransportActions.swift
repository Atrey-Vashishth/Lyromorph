import Foundation

public struct TransportActions: Sendable {
    public var playPause: @Sendable () -> Void
    public var next: @Sendable () -> Void
    public var previous: @Sendable () -> Void
    public var seek: @Sendable (TimeInterval) -> Void

    public init(
        playPause: @escaping @Sendable () -> Void = {},
        next: @escaping @Sendable () -> Void = {},
        previous: @escaping @Sendable () -> Void = {},
        seek: @escaping @Sendable (TimeInterval) -> Void = { _ in }
    ) {
        self.playPause = playPause
        self.next = next
        self.previous = previous
        self.seek = seek
    }
}
