import CoreGraphics
import CoreText
import Foundation

public struct WordTextureKey: Hashable, Sendable {
    public let text: String
    public let fontName: String
    public let fontSizePoints: Int

    public init(text: String, fontName: String, fontSizePoints: Int) {
        self.text = text
        self.fontName = fontName
        self.fontSizePoints = max(1, min(256, fontSizePoints))
    }
}

@MainActor
public final class CoreTextWordTextureCache {
    public static let defaultMaximumEntries = 64

    public let maximumEntries: Int
    private var entries: [WordTextureKey: CGImage] = [:]
    private var lruOrder: [WordTextureKey] = []

    public init(maximumEntries: Int = CoreTextWordTextureCache.defaultMaximumEntries) {
        self.maximumEntries = max(1, maximumEntries)
    }

    public var entryCount: Int { entries.count }

    public func contains(_ key: WordTextureKey) -> Bool {
        entries[key] != nil
    }

    public func image(for key: WordTextureKey) -> CGImage? {
        if let existing = entries[key] {
            touch(key)
            return existing
        }
        guard let rendered = Self.rasterize(key: key) else { return nil }
        entries[key] = rendered
        touch(key)
        while lruOrder.count > maximumEntries {
            let evicted = lruOrder.removeFirst()
            entries.removeValue(forKey: evicted)
        }
        return rendered
    }

    private func touch(_ key: WordTextureKey) {
        lruOrder.removeAll { $0 == key }
        lruOrder.append(key)
    }

    private static func rasterize(key: WordTextureKey) -> CGImage? {
        let font = CTFontCreateWithName(key.fontName as CFString, CGFloat(key.fontSizePoints), nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(rawValue: kCTFontAttributeName as String): font,
            NSAttributedString.Key(rawValue: kCTForegroundColorAttributeName as String): CGColor.white
        ]
        let attributed = NSAttributedString(string: key.text.isEmpty ? " " : key.text, attributes: attributes)
        let line = CTLineCreateWithAttributedString(attributed)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let width = ceil(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let height = ceil(ascent + descent + leading)
        let pxWidth = max(4, min(2_048, Int(width) + 16))
        let pxHeight = max(4, min(512, Int(height) + 12))

        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: pxWidth,
                  height: pxHeight,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }

        ctx.clear(CGRect(x: 0, y: 0, width: pxWidth, height: pxHeight))
        ctx.textPosition = CGPoint(x: 8, y: max(4, descent + 6))
        CTLineDraw(line, ctx)
        return ctx.makeImage()
    }
}
