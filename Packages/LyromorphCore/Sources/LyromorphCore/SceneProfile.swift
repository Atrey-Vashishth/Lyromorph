import Foundation

public struct SceneProfile: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var theme: VisualizerThemeKind
    public var backgroundMode: BackgroundMode
    public var showsClock: Bool
    public var edgeGlowEnabled: Bool
    public var edgeGlowStyle: EdgeGlowAnimationStyle
    public var isBuiltIn: Bool

    public init(
        id: String,
        name: String,
        theme: VisualizerThemeKind,
        backgroundMode: BackgroundMode,
        showsClock: Bool,
        edgeGlowEnabled: Bool,
        edgeGlowStyle: EdgeGlowAnimationStyle,
        isBuiltIn: Bool = false
    ) {
        self.id = id
        self.name = name
        self.theme = theme
        self.backgroundMode = backgroundMode
        self.showsClock = showsClock
        self.edgeGlowEnabled = edgeGlowEnabled
        self.edgeGlowStyle = edgeGlowStyle
        self.isBuiltIn = isBuiltIn
    }

    public func applied(to settings: AppSettings) -> AppSettings {
        var copy = settings
        copy.selectedTheme = theme
        copy.backgroundMode = backgroundMode
        copy.backdropMode = backgroundMode == .pureBlack ? .pureBlack : .ambientCanvas
        copy.showsClock = showsClock
        copy.edgeGlow.isEnabled = edgeGlowEnabled
        copy.edgeGlow.animationStyle = edgeGlowStyle
        return copy
    }

    public static let builtInProfiles: [SceneProfile] = [
        SceneProfile(
            id: "built-in-late-night",
            name: "Late Night",
            theme: .constellation,
            backgroundMode: .pureBlack,
            showsClock: false,
            edgeGlowEnabled: true,
            edgeGlowStyle: .breathingPulse,
            isBuiltIn: true
        ),
        SceneProfile(
            id: "built-in-neon-drive",
            name: "Neon Drive",
            theme: .kineticTypography,
            backgroundMode: .fluidArtworkMask,
            showsClock: false,
            edgeGlowEnabled: true,
            edgeGlowStyle: .spectrumWave,
            isBuiltIn: true
        ),
        SceneProfile(
            id: "built-in-ambient-desk",
            name: "Ambient Desk",
            theme: .styleAmbientLockScreen,
            backgroundMode: .ambientMesh,
            showsClock: true,
            edgeGlowEnabled: true,
            edgeGlowStyle: .auroraDrift,
            isBuiltIn: true
        ),
        SceneProfile(
            id: "built-in-minimal-focus",
            name: "Minimal Focus",
            theme: .minimalCanvas,
            backgroundMode: .pureBlack,
            showsClock: false,
            edgeGlowEnabled: false,
            edgeGlowStyle: .flowingGradient,
            isBuiltIn: true
        )
    ]
}

public enum QuickSwitcherItemKind: String, Codable, Hashable, Sendable {
    case profile
    case theme
}

public struct QuickSwitcherItem: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var kind: QuickSwitcherItemKind
    public var theme: VisualizerThemeKind?
    public var profile: SceneProfile?

    public init(
        id: String,
        title: String,
        subtitle: String,
        kind: QuickSwitcherItemKind,
        theme: VisualizerThemeKind? = nil,
        profile: SceneProfile? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.theme = theme
        self.profile = profile
    }
}

public enum QuickSwitcherSearch {
    public static func search(query: String, profiles: [SceneProfile]) -> [QuickSwitcherItem] {
        let profileItems = profiles.map { profile in
            QuickSwitcherItem(
                id: "profile:\(profile.id)",
                title: profile.name,
                subtitle: profile.isBuiltIn ? "Built-in Scene · \(profile.theme.displayName)" : "Custom Scene · \(profile.theme.displayName)",
                kind: .profile,
                theme: profile.theme,
                profile: profile
            )
        }
        let themeItems = VisualizerThemeKind.allCases.map { theme in
            let sectionTitle = theme.family?.displayName ?? "Classic"
            return QuickSwitcherItem(
                id: "theme:\(theme.rawValue)",
                title: theme.displayName,
                subtitle: sectionTitle,
                kind: .theme,
                theme: theme,
                profile: nil
            )
        }
        let allItems = profileItems + themeItems
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return allItems }

        let scored: [(item: QuickSwitcherItem, score: Int, index: Int)] = allItems.enumerated().compactMap { index, item in
            guard let score = fuzzyScore(query: trimmed, candidate: item.title.lowercased(), secondary: item.subtitle.lowercased()) else {
                return nil
            }
            let kindBonus = item.kind == .profile ? 15 : 0
            return (item: item, score: score + kindBonus, index: index)
        }
        return scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.index < rhs.index
        }.map(\.item)
    }

    private static func fuzzyScore(query: String, candidate: String, secondary: String) -> Int? {
        if candidate == query { return 1_000 }
        if candidate.hasPrefix(query) { return 850 - (candidate.count - query.count) }
        if let range = candidate.range(of: query) {
            let offset = candidate.distance(from: candidate.startIndex, to: range.lowerBound)
            return 700 - offset
        }
        if let titleSubseq = subsequenceScore(query: query, target: candidate) {
            return 450 + titleSubseq
        }
        if secondary.contains(query) {
            return 300
        }
        return nil
    }

    private static func subsequenceScore(query: String, target: String) -> Int? {
        let queryChars = Array(query)
        let targetChars = Array(target)
        var qIndex = 0
        var score = 0
        var lastMatch = -2
        for (tIndex, char) in targetChars.enumerated() {
            if qIndex < queryChars.count && char == queryChars[qIndex] {
                if tIndex == lastMatch + 1 {
                    score += 12
                } else if tIndex == 0 || targetChars[tIndex - 1] == " " {
                    score += 10
                } else {
                    score += 4
                }
                lastMatch = tIndex
                qIndex += 1
            }
        }
        guard qIndex == queryChars.count else { return nil }
        return score - (targetChars.count - queryChars.count)
    }
}
