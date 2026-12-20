import AppKit
import SwiftUI
import LyromorphCore

public enum TypographyResolver {
    public static func scaled(_ points: Double, settings: TypographySettings) -> Double {
        let safePoints = (points.isFinite && points > 0) ? points : 1
        let clamped = TypographySettings(font: settings.font, textScale: settings.textScale)
        return max(1, safePoints * clamped.textScale)
    }

    public static func font(
        points: Double,
        weight: Font.Weight = .regular,
        settings: TypographySettings
    ) -> Font {
        let size = CGFloat(scaled(points, settings: settings))
        return resolveFont(size: size, weight: weight, choice: settings.font)
    }

    public static func fittedFont(
        points: Double,
        weight: Font.Weight = .regular,
        choice: LyricFontChoice
    ) -> Font {
        let safePoints = (points.isFinite && points > 0) ? points : 1
        return resolveFont(size: CGFloat(max(1, safePoints)), weight: weight, choice: choice)
    }

    private static func resolveFont(
        size: CGFloat,
        weight: Font.Weight,
        choice: LyricFontChoice
    ) -> Font {
        switch choice {
        case .sfPro:
            return .system(size: size, weight: weight, design: .default)
        case .sfRounded:
            return .system(size: size, weight: weight, design: .rounded)
        case .newYork:
            return .system(size: size, weight: weight, design: .serif)
        case .helveticaNeue:
            return namedSystemFont(family: "Helvetica Neue", size: size, weight: weight)
        case .avenirNext:
            return namedSystemFont(family: "Avenir Next", size: size, weight: weight)
        case .futura:
            return namedSystemFont(family: "Futura", size: size, weight: weight)
        case .didot:
            return namedSystemFont(family: "Didot", size: size, weight: weight)
        }
    }

    private static func namedSystemFont(family: String, size: CGFloat, weight: Font.Weight) -> Font {
        let nsWeight = nsFontWeight(weight)
        let descriptor = NSFontDescriptor(fontAttributes: [
            .family: family,
            .traits: [NSFontDescriptor.TraitKey.weight: nsWeight]
        ])
        if let nsFont = NSFont(descriptor: descriptor, size: size),
           nsFont.familyName?.caseInsensitiveCompare(family) == .orderedSame {
            return Font(nsFont)
        }
        if let fallback = NSFont(name: family, size: size) {
            let converted = nsWeight >= .semibold
                ? NSFontManager.shared.convert(fallback, toHaveTrait: .boldFontMask)
                : fallback
            return Font(converted)
        }
        return .system(size: size, weight: weight, design: .default)
    }

    private static func nsFontWeight(_ weight: Font.Weight) -> NSFont.Weight {
        switch weight {
        case .ultraLight: .ultraLight
        case .thin: .thin
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        default: .regular
        }
    }
}
