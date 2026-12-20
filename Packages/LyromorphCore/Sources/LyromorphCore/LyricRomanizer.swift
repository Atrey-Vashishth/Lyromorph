import Foundation

public enum LyricRomanizer {
    private static let nonLatinPattern = #"[^\p{Latin}\p{Common}\p{Inherited}]"#

    public static func romanize(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard trimmed.range(of: nonLatinPattern, options: .regularExpression) != nil else {
            return nil
        }
        guard let transformed = trimmed.applyingTransform(.toLatin, reverse: false) else {
            return nil
        }
        let cleaned = transformed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, cleaned != trimmed else { return nil }
        return cleaned
    }
}
