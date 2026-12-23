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
        let halfPoints = Int((max(1, size) * 2).rounded())
        let roundedSize = CGFloat(halfPoints) / 2.0
        let key = FontCacheKey(family: family, halfPoints: halfPoints, weight: nsWeight.rawValue)
        if let cached = NamedFontCache.shared.font(for: key) {
            return Font(cached)
        }
        let descriptor = NSFontDescriptor(fontAttributes: [
            .family: family,
            .traits: [NSFontDescriptor.TraitKey.weight: nsWeight]
        ])
        if let nsFont = NSFont(descriptor: descriptor, size: roundedSize),
           nsFont.familyName?.caseInsensitiveCompare(family) == .orderedSame {
            NamedFontCache.shared.store(nsFont, for: key)
            return Font(nsFont)
        }
        if let fallback = NSFont(name: family, size: roundedSize) {
            let converted = nsWeight >= .semibold
                ? NSFontManager.shared.convert(fallback, toHaveTrait: .boldFontMask)
                : fallback
            NamedFontCache.shared.store(converted, for: key)
            return Font(converted)
        }
        return .system(size: size, weight: weight, design: .default)
    }

    private struct FontCacheKey: Hashable, Sendable {
        let family: String
        let halfPoints: Int
        let weight: CGFloat
    }

    private final class NamedFontCache: @unchecked Sendable {
        static let shared = NamedFontCache()
        private let lock = NSLock()
        private var storage: [FontCacheKey: NSFont] = [:]
        private var order: [FontCacheKey] = []
        private let limit = 256

        func font(for key: FontCacheKey) -> NSFont? {
            lock.lock()
            defer { lock.unlock() }
            return storage[key]
        }

        func store(_ font: NSFont, for key: FontCacheKey) {
            lock.lock()
            defer { lock.unlock() }
            if storage[key] == nil {
                order.append(key)
            }
            storage[key] = font
            while order.count > limit {
                let evicted = order.removeFirst()
                storage.removeValue(forKey: evicted)
            }
        }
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
