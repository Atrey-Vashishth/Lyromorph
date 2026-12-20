import Foundation
import LyromorphCore
import simd

public enum LyricsTimeline {
    public static func activeLine(in lyrics: TimedTrackLyrics, at position: TimeInterval) -> Int? {
        lyrics.lines.firstIndex { position >= $0.start && position < $0.end }
    }

    public static func activeWord(in lyrics: TimedTrackLyrics, at position: TimeInterval) -> (line: Int, word: Int)? {
        for (lineIndex, line) in lyrics.lines.enumerated() {
            for (wordIndex, word) in line.words.enumerated() where position >= word.start && position < word.end {
                return (lineIndex, wordIndex)
            }
        }
        return nil
    }

    public static func upcomingLine(in lyrics: TimedTrackLyrics, at position: TimeInterval) -> Int? {
        lyrics.lines.firstIndex { $0.start > position }
    }
}

public struct RenderInvalidation<Value: Equatable> {
    private var previous: Value?
    public init() {}

    public mutating func needsDisplay(for value: Value) -> Bool {
        guard previous != value else { return false }
        previous = value
        return true
    }
}

public struct MapMountBudget: Sendable {
    public static let maximumLiveMaps = 2
    public private(set) var visibleIDs: [String] = []
    public init() {}
    public static func liveMapIDs(for ids: [String]) -> Set<String> {
        var budget = Self()
        for id in ids { budget.mount(id) }
        return Set(budget.visibleIDs)
    }
    public mutating func mount(_ id: String) {
        visibleIDs.removeAll { $0 == id }
        visibleIDs.append(id)
        if visibleIDs.count > Self.maximumLiveMaps { visibleIDs.removeFirst() }
    }
}

public struct EdgeGlowUniforms {
    public var viewportSize = SIMD2<Float>(1_440, 900)
    public var time: Float = 0
    public var thickness: Float = 0.35
    public var intensity: Float = 0.8
    public var audioReactivity: Float = 0.65
    public var bass: Float = 0
    public var onsetPulse: Float = 0
    public var rms: Float = 0
    public var animationStyle: UInt32 = 0
    public var colorCount: UInt32 = 4
    public var cornerRadius: Float = 28
    public var colors = (
        SIMD4<Float>(0.24, 0.48, 0.95, 1),
        SIMD4<Float>(0.45, 0.24, 0.8, 1),
        SIMD4<Float>(0.2, 0.78, 0.95, 1),
        SIMD4<Float>(0.1, 0.2, 0.5, 1)
    )
    public var speed: Float = 1
    public var safeAreaTop: Float = 0
    public var topExclusionWidth: Float = 0
    public var safeAreaPadding: Float = 0

    public init() {}
}
