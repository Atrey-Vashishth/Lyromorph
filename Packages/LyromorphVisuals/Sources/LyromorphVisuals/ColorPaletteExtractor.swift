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

    public func isFinished(at time: TimeInterval, allowsMotion: Bool = true) -> Bool {
        !allowsMotion || (time - startedAt) >= Self.duration - 0.000_001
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
        let totalPixels = width * height
        var sumLuminance = 0.0
        var sumR = 0.0
        var sumG = 0.0
        var sumB = 0.0
        var tintedSumR = 0.0
        var tintedSumG = 0.0
        var tintedSumB = 0.0
        var tintedCount = 0

        for index in 0..<totalPixels {
            let offset = index * 4
            let red = Double(pixels[offset]) / 255
            let green = Double(pixels[offset + 1]) / 255
            let blue = Double(pixels[offset + 2]) / 255
            let lum = 0.2126 * red + 0.7152 * green + 0.0722 * blue
            sumLuminance += lum
            sumR += red
            sumG += green
            sumB += blue
            if lum > 0.08 {
                tintedSumR += red
                tintedSumG += green
                tintedSumB += blue
                tintedCount += 1
            }
            let key = (Int(red * 15) << 8) | (Int(green * 15) << 4) | Int(blue * 15)
            histogram[key].count += 1
            histogram[key].red += red
            histogram[key].green += green
            histogram[key].blue += blue
        }

        var vibrantCandidates: [Candidate] = []
        var mutedCandidates: [Candidate] = []
        var vibrantPixelCount = 0
        var mutedPixelCount = 0

        for swatch in histogram where swatch.count > 0 {
            let count = Double(swatch.count)
            let color = LyromorphCore.RGBColor(
                red: swatch.red / count,
                green: swatch.green / count,
                blue: swatch.blue / count
            )
            let saturation = color.saturation
            let luminance = color.luminance
            if luminance > 0.07, saturation > 0.20 {
                vibrantPixelCount += swatch.count
                let score = count * (0.4 + saturation) * (0.5 + luminance)
                vibrantCandidates.append(Candidate(color: color, score: score))
            }
            if luminance > 0.05, saturation > 0.08 {
                mutedPixelCount += swatch.count
                let score = count * (0.3 + saturation) * (0.4 + luminance)
                mutedCandidates.append(Candidate(color: color, score: score))
            }
        }

        vibrantCandidates.sort { $0.score > $1.score }
        mutedCandidates.sort { $0.score > $1.score }

        if vibrantPixelCount >= 20 || mutedPixelCount >= 40 {
            var selected: [LyromorphCore.RGBColor] = []
            if vibrantPixelCount >= 20 {
                for candidate in vibrantCandidates {
                    if selected.allSatisfy({ colorDistance($0, candidate.color) > 0.20 }) {
                        selected.append(candidate.color)
                    }
                    if selected.count == 3 { break }
                }
            }
            if selected.count < 3 {
                for candidate in mutedCandidates {
                    if selected.allSatisfy({ colorDistance($0, candidate.color) > 0.16 }) {
                        selected.append(candidate.color)
                    }
                    if selected.count == 3 { break }
                }
            }
            if let primary = selected.first {
                let primaryHSV = HSVColor(rgb: primary)
                let secondary: LyromorphCore.RGBColor
                if selected.count > 1 {
                    secondary = selected[1]
                } else {
                    secondary = HSVColor(
                        hue: (primaryHSV.hue + 0.04).truncatingRemainder(dividingBy: 1.0),
                        saturation: min(1.0, primaryHSV.saturation * 1.05),
                        brightness: max(0.24, primaryHSV.brightness * 0.65)
                    ).rgb
                }
                let accent: LyromorphCore.RGBColor
                if selected.count > 2 {
                    accent = selected[2]
                } else {
                    accent = HSVColor(
                        hue: selected.count == 1 ? (primaryHSV.hue + 0.97).truncatingRemainder(dividingBy: 1.0) : primaryHSV.hue,
                        saturation: max(0.22, primaryHSV.saturation * 0.78),
                        brightness: min(1.0, max(0.80, primaryHSV.brightness * 1.15))
                    ).rgb
                }
                let highlight: LyromorphCore.RGBColor
                if accent.luminance < 0.55 {
                    let accentHSV = HSVColor(rgb: accent)
                    let boosted = HSVColor(
                        hue: accentHSV.hue,
                        saturation: accentHSV.saturation,
                        brightness: max(0.88, accentHSV.brightness)
                    ).rgb
                    if boosted.luminance < 0.55 {
                        // Blend toward white just enough to guarantee >= 0.55 relative luminance (~6:1+ on dark glass).
                        let denom = max(0.01, 1.0 - boosted.luminance)
                        let mix = min(1.0, max(0.0, (0.55 - boosted.luminance) / denom))
                        highlight = LyromorphCore.RGBColor(
                            red: boosted.red + (1.0 - boosted.red) * mix,
                            green: boosted.green + (1.0 - boosted.green) * mix,
                            blue: boosted.blue + (1.0 - boosted.blue) * mix
                        )
                    } else {
                        highlight = boosted
                    }
                } else {
                    highlight = accent
                }
                let mixedR = 0.7 * primary.red + 0.3 * secondary.red
                let mixedG = 0.7 * primary.green + 0.3 * secondary.green
                let mixedB = 0.7 * primary.blue + 0.3 * secondary.blue
                let baseLum = 0.2126 * mixedR + 0.7152 * mixedG + 0.0722 * mixedB
                let scale = min(0.08, 0.055 / max(0.01, baseLum))
                let background = LyromorphCore.RGBColor(
                    red: mixedR * scale,
                    green: mixedG * scale,
                    blue: mixedB * scale
                )
                return ColorPalette(
                    primary: primary,
                    secondary: secondary,
                    accent: accent,
                    deepBackground: background,
                    highlight: highlight
                )
            }
        }

        // Monochrome / neutral path (white, black, silver, B&W covers)
        let meanLuminance = sumLuminance / Double(totalPixels)
        let avgR = tintedCount > 0 ? tintedSumR / Double(tintedCount) : sumR / Double(totalPixels)
        let avgG = tintedCount > 0 ? tintedSumG / Double(tintedCount) : sumG / Double(totalPixels)
        let avgB = tintedCount > 0 ? tintedSumB / Double(tintedCount) : sumB / Double(totalPixels)
        let maxVal = max(avgR, avgG, avgB)
        let minVal = min(avgR, avgG, avgB)
        let tr: Double
        let tg: Double
        let tb: Double
        if maxVal < 0.02 || (maxVal - minVal) < 0.025 {
            tr = 1.0
            tg = 1.0
            tb = 1.0
        } else {
            tr = avgR / maxVal
            tg = avgG / maxVal
            tb = avgB / maxVal
        }
        func scaled(_ level: Double) -> LyromorphCore.RGBColor {
            LyromorphCore.RGBColor(red: tr * level, green: tg * level, blue: tb * level)
        }
        if meanLuminance >= 0.55 {
            return ColorPalette(
                primary: scaled(0.78),
                secondary: scaled(0.46),
                accent: scaled(0.94),
                deepBackground: scaled(0.045),
                highlight: scaled(0.98)
            )
        } else if meanLuminance >= 0.22 {
            return ColorPalette(
                primary: scaled(0.64),
                secondary: scaled(0.36),
                accent: scaled(0.86),
                deepBackground: scaled(0.035),
                highlight: scaled(0.95)
            )
        } else {
            return ColorPalette(
                primary: scaled(0.44),
                secondary: scaled(0.24),
                accent: scaled(0.68),
                deepBackground: scaled(0.02),
                highlight: scaled(0.88)
            )
        }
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
