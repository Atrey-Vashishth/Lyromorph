import Foundation

public enum LyricFontChoice: String, Codable, CaseIterable, Hashable, Sendable {
    case sfPro, sfRounded, newYork, helveticaNeue, avenirNext, futura, didot

    public var displayName: String {
        switch self {
        case .sfPro: "SF Pro"
        case .sfRounded: "SF Rounded"
        case .newYork: "New York"
        case .helveticaNeue: "Helvetica Neue"
        case .avenirNext: "Avenir Next"
        case .futura: "Futura"
        case .didot: "Didot"
        }
    }
}

public struct TypographySettings: Codable, Hashable, Sendable {
    public var font: LyricFontChoice
    public var textScale: Double

    public init(font: LyricFontChoice = .sfPro, textScale: Double = 1) {
        self.font = font
        self.textScale = textScale.isFinite ? min(1.5, max(0.75, textScale)) : 1
    }

    private enum CodingKeys: String, CodingKey {
        case font, textScale
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            font: container.decodeIfPresent(LyricFontChoice.self, forKey: .font) ?? .sfPro,
            textScale: container.decodeIfPresent(Double.self, forKey: .textScale) ?? 1
        )
    }
}
