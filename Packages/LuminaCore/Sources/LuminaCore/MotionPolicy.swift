import Foundation

public enum MotionPolicy {
    public static func allowsAmbientMotion(systemReducedMotion: Bool, userPaused: Bool, isActive: Bool = true) -> Bool {
        !systemReducedMotion && !userPaused && isActive
    }
}
