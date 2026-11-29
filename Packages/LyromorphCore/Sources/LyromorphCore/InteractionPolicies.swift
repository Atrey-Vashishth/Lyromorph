import Foundation

public enum HUDAutoHidePolicy {
    public static func shouldHide(idleTime: TimeInterval, isScrubbing: Bool, hasFocusedControl: Bool) -> Bool {
        idleTime >= 3 && !isScrubbing && !hasFocusedControl
    }
}

public struct LatestOperation: Sendable {
    private var generation: UInt64 = 0

    public init() {}

    public mutating func begin() -> UInt64 {
        generation &+= 1
        return generation
    }

    public func isCurrent(_ operation: UInt64) -> Bool {
        operation == generation
    }
}
