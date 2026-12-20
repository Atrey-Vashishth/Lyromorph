import CoreGraphics
import Foundation
import ImageIO
import LyromorphCore
import SwiftUI

public extension LyromorphCore.RGBColor {
    var swiftUIColor: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity) }

    func interpolated(to other: LyromorphCore.RGBColor, progress: Double) -> LyromorphCore.RGBColor {
        let t = progress.isFinite ? min(1, max(0, progress)) : 0
        return LyromorphCore.RGBColor(
            red: red + (other.red - red) * t,
            green: green + (other.green - green) * t,
            blue: blue + (other.blue - blue) * t,
            opacity: opacity + (other.opacity - opacity) * t
        )
    }
}

public extension ColorPalette {
    func interpolated(to other: ColorPalette, progress: Double) -> ColorPalette {
        ColorPalette(
            primary: primary.interpolated(to: other.primary, progress: progress),
            secondary: secondary.interpolated(to: other.secondary, progress: progress),
            accent: accent.interpolated(to: other.accent, progress: progress),
            deepBackground: deepBackground.interpolated(to: other.deepBackground, progress: progress),
            highlight: highlight.interpolated(to: other.highlight, progress: progress)
        )
    }
}

public struct PaletteInterpolator: Sendable {
    public static let duration: TimeInterval = 1.2
    private let source: ColorPalette
    private let target: ColorPalette
    private let startedAt: TimeInterval
    public var targetPalette: ColorPalette { target }

    public init(from source: ColorPalette, to target: ColorPalette, startedAt: TimeInterval) {
        self.source = source
        self.target = target
        self.startedAt = startedAt
    }

    public func palette(at time: TimeInterval, allowsMotion: Bool = true) -> ColorPalette {
        guard allowsMotion else { return target }
        return source.interpolated(to: target, progress: (time - startedAt) / Self.duration)
    }
}

public enum ColorPaletteExtractor {
    /// CPU work is synchronous by design; callers invoke it from a detached task, never MainActor.
    public static func extract(from data: Data) -> ColorPalette? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 64,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let width = 64
        let height = 64
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }

        var histogram = [Swatch](repeating: Swatch(), count: 4_096)
        for index in 0..<(width * height) {
            let offset = index * 4
            let red = Double(pixels[offset]) / 255
            let green = Double(pixels[offset + 1]) / 255
            let blue = Double(pixels[offset + 2]) / 255
            let key = (Int(red * 15) << 8) | (Int(green * 15) << 4) | Int(blue * 15)
            histogram[key].count += 1
            histogram[key].red += red
            histogram[key].green += green
            histogram[key].blue += blue
        }
        let candidates = histogram.enumerated().compactMap { item -> Candidate? in
            guard item.element.count > 0 else { return nil }
            let count = Double(item.element.count)
            let color = LyromorphCore.RGBColor(
                red: item.element.red / count,
                green: item.element.green / count,
                blue: item.element.blue / count
            )
            let saturation = color.saturation
            let luminance = color.luminance
            guard luminance > 0.07, saturation > 0.2 else { return nil }
            let score = count * (0.4 + saturation) * (0.5 + luminance)
            return Candidate(color: color, score: score)
        }.sorted { $0.score > $1.score }

        var selected: [LyromorphCore.RGBColor] = []
        for candidate in candidates {
            let distinct = selected.allSatisfy { colorDistance($0, candidate.color) > 0.2 }
            if distinct { selected.append(candidate.color) }
            if selected.count == 3 { break }
        }
        guard let primary = selected.first ?? candidates.first?.color else { return .fallback }
        let secondary = selected.count > 1 ? selected[1] : LyromorphCore.RGBColor(red: primary.blue, green: primary.red, blue: primary.green)
        let accent = selected.count > 2 ? selected[2] : LyromorphCore.RGBColor(
            red: min(1, primary.red * 0.6 + 0.35),
            green: min(1, primary.green * 0.8 + 0.25),
            blue: min(1, primary.blue * 0.7 + 0.3)
        )
        let background = LyromorphCore.RGBColor(red: primary.red * 0.07, green: primary.green * 0.07, blue: primary.blue * 0.07)
        return ColorPalette(primary: primary, secondary: secondary, accent: accent, deepBackground: background)
    }

    private static func colorDistance(_ lhs: LyromorphCore.RGBColor, _ rhs: LyromorphCore.RGBColor) -> Double {
        let red = lhs.red - rhs.red
        let green = lhs.green - rhs.green
        let blue = lhs.blue - rhs.blue
        return sqrt(red * red + green * green + blue * blue)
    }
}

private struct Swatch {
    var count = 0
    var red = 0.0
    var green = 0.0
    var blue = 0.0
}

private struct Candidate {
    var color: LyromorphCore.RGBColor
    var score: Double
}

private extension LyromorphCore.RGBColor {
    var saturation: Double {
        let maximum = max(red, green, blue)
        let minimum = min(red, green, blue)
        return maximum == 0 ? 0 : (maximum - minimum) / maximum
    }
    var luminance: Double { 0.2126 * red + 0.7152 * green + 0.0722 * blue }
}
