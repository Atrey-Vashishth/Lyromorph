import Foundation

public enum ScreensaverPolicy {
    public static let mouseDismissDeadzone: Double = 12

    public static func shouldActivate(
        idleTime: TimeInterval,
        timeout: TimeInterval,
        isPlaying: Bool,
        allowPaused: Bool
    ) -> Bool {
        idleTime >= timeout && (isPlaying || allowPaused)
    }

    public static func shouldDismiss(mouseDelta: Double) -> Bool {
        mouseDelta > mouseDismissDeadzone
    }

    public static func shouldPreventDisplaySleep(isVisible: Bool, isPlaying: Bool) -> Bool {
        isVisible && isPlaying
    }

    public static func shouldPresentClockOnly(isScreensaver: Bool, isPlaying: Bool) -> Bool {
        isScreensaver && !isPlaying
    }
}
