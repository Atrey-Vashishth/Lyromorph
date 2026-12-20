import SwiftUI
import LyromorphCore

enum NativeExpressiveBadge {
    static func symbolName(for text: String) -> String? {
        let words = Set(
            text.lowercased()
                .split { !$0.isLetter }
                .map(String.init)
        )
        let rules: [(keywords: [String], symbol: String)] = [
            (["rain", "storm", "thunder"], "cloud.rain"),
            (["night", "moon", "midnight", "stars", "starlight"], "moon.stars"),
            (["fire", "flame", "burn"], "flame"),
            (["heart", "love", "darling"], "heart"),
            (["plane", "fly", "flight", "airport"], "airplane"),
            (["spark", "sparkle", "glow", "shine"], "sparkles"),
            (["song", "music", "melody", "sing"], "music.note")
        ]
        for rule in rules {
            if rule.keywords.contains(where: { words.contains($0) }) {
                return rule.symbol
            }
        }
        return nil
    }
}

struct NativeMessageBubble: View {
    let text: String
    let isOutgoing: Bool
    let accentColor: Color
    let typography: TypographySettings
    let symbolName: String?

    init(
        text: String,
        isOutgoing: Bool,
        accentColor: Color,
        typography: TypographySettings,
        symbolName: String? = nil
    ) {
        self.text = text
        self.isOutgoing = isOutgoing
        self.accentColor = accentColor
        self.typography = typography
        self.symbolName = symbolName
    }

    var body: some View {
        HStack(spacing: 8) {
            if let symbolName, !isOutgoing {
                Image(systemName: symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(TypographyResolver.font(points: 19, weight: .medium, settings: typography))
                .foregroundStyle(.white)
            if let symbolName, isOutgoing {
                Image(systemName: symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background {
            if isOutgoing {
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .fill(accentColor)
            } else {
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .fill(Color(red: 0.149, green: 0.149, blue: 0.161).opacity(0.65))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .stroke(.white.opacity(0.12), lineWidth: 1)
                    )
            }
        }
    }
}

struct NativeLandmarkSlot: View {
    let landmark: LandmarkCue
    let isLive: Bool
    let allowsMotion: Bool

    var body: some View {
        if isLive {
            LandmarkSceneCard(landmark: landmark, allowsMotion: allowsMotion)
        } else {
            Label(landmark.name, systemImage: "map.fill")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white.opacity(0.78))
                .frame(maxWidth: .infinity, minHeight: 88)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(.white.opacity(0.12), lineWidth: 1)
                )
        }
    }
}
