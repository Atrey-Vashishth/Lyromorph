import Foundation

enum SceneEngine {
    enum CutsceneScene: Equatable, Sendable {
        case lyrics, artwork, map, messages
    }

    static func portalProgress(position: TimeInterval, start: TimeInterval, end: TimeInterval) -> Double {
        PresentationPrimitives.progress(position: position, start: start, end: end)
    }

    static func textPrefix(_ text: String, characterCount: Int) -> String {
        guard characterCount > 0 else { return "" }
        return String(text.prefix(characterCount))
    }

    static func scriptLineIndices(active: Int) -> [Int] {
        guard active >= 0 else { return [] }
        return Array(max(0, active - 7)...active)
    }

    static func cutsceneScene(
        position: TimeInterval,
        hasArtwork: Bool,
        hasLandmark: Bool
    ) -> CutsceneScene {
        guard position.isFinite, position >= 0 else { return .lyrics }
        let cyclePosition = position.truncatingRemainder(dividingBy: 8)
        switch cyclePosition {
        case ..<2:
            return hasArtwork ? .artwork : .lyrics
        case ..<4:
            return hasLandmark ? .map : .lyrics
        case ..<6:
            return .messages
        default:
            return .lyrics
        }
    }
}
