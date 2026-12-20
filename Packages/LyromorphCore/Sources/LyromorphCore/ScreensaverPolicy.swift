import Foundation

public enum ScreensaverPolicy {
    public static let mouseDismissDeadzone: Double = 12

    public static func shouldActivate(
        idleTime: TimeInterval,
        timeout: TimeInterval,
        isPlaying: Bool,
        allowPaused: Bool,
        playerEnabled: Bool = true,
        showsClock: Bool = true
    ) -> Bool {
        guard playerEnabled || showsClock else { return false }
        return idleTime >= timeout && (isPlaying || allowPaused)
    }

    public static func shouldDismiss(mouseDelta: Double) -> Bool {
        mouseDelta > mouseDismissDeadzone
    }

    public static func shouldPreventDisplaySleep(isVisible: Bool, isPlaying: Bool) -> Bool {
        isVisible && isPlaying
    }

    public static func shouldHoldDisplaySleep(
        keepAwake: Bool,
        isPlaying: Bool,
        screensaverVisible: Bool
    ) -> Bool {
        isPlaying && (keepAwake || screensaverVisible)
    }

    public static func shouldPresentClockOnly(
        isScreensaver: Bool,
        isPlaying: Bool,
        playerEnabled: Bool = true,
        showsClock: Bool = true
    ) -> Bool {
        guard isScreensaver else { return false }
        if !playerEnabled {
            return showsClock
        }
        return !isPlaying
    }
}
