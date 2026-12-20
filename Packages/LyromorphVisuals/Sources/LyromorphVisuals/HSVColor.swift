import CoreGraphics
import Foundation
import LyromorphCore

public struct HSVColor: Equatable, Sendable {
    public var hue: Double
    public var saturation: Double
    public var brightness: Double

    public init(hue: Double, saturation: Double, brightness: Double) {
        self.hue = Self.clampUnit(hue)
        self.saturation = Self.clampUnit(saturation)
        self.brightness = Self.clampUnit(brightness)
    }

    public init(rgb: LyromorphCore.RGBColor) {
        let r = Self.clampUnit(rgb.red)
        let g = Self.clampUnit(rgb.green)
        let b = Self.clampUnit(rgb.blue)
        let maxVal = max(r, g, b)
        let minVal = min(r, g, b)
        let delta = maxVal - minVal

        let brightness = maxVal
        let saturation = maxVal == 0 ? 0 : delta / maxVal
        let hue: Double
        if delta == 0 {
            hue = 0
        } else if maxVal == r {
            let segment = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
            hue = (segment < 0 ? segment + 6 : segment) / 6
        } else if maxVal == g {
            hue = (((b - r) / delta) + 2) / 6
        } else {
            hue = (((r - g) / delta) + 4) / 6
        }

        self.init(hue: hue, saturation: saturation, brightness: brightness)
    }

    public var rgb: LyromorphCore.RGBColor {
        let h = Self.clampUnit(hue)
        let s = Self.clampUnit(saturation)
        let v = Self.clampUnit(brightness)

        if s == 0 {
            return LyromorphCore.RGBColor(red: v, green: v, blue: v)
        }

        let sector = (h * 6).truncatingRemainder(dividingBy: 6)
        let index = Int(floor(sector))
        let fraction = sector - Double(index)
        let p = v * (1 - s)
        let q = v * (1 - s * fraction)
        let t = v * (1 - s * (1 - fraction))

        switch index {
        case 0: return LyromorphCore.RGBColor(red: v, green: t, blue: p)
        case 1: return LyromorphCore.RGBColor(red: q, green: v, blue: p)
        case 2: return LyromorphCore.RGBColor(red: p, green: v, blue: t)
        case 3: return LyromorphCore.RGBColor(red: p, green: q, blue: v)
        case 4: return LyromorphCore.RGBColor(red: t, green: p, blue: v)
        default: return LyromorphCore.RGBColor(red: v, green: p, blue: q)
        }
    }

    public var hexString: String {
        let color = rgb
        let r = Int((color.red * 255).rounded())
        let g = Int((color.green * 255).rounded())
        let b = Int((color.blue * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    public init?(hex: String) {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard trimmed.count == 6, let value = UInt32(trimmed, radix: 16) else { return nil }
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        self.init(rgb: LyromorphCore.RGBColor(red: red, green: green, blue: blue))
    }

    public static func fromWheelPoint(
        _ point: CGPoint,
        radius: Double,
        brightness: Double
    ) -> HSVColor {
        guard radius.isFinite, radius > 0, point.x.isFinite, point.y.isFinite else {
            return HSVColor(hue: 0, saturation: 0, brightness: brightness)
        }
        let dx = Double(point.x) - radius
        let dy = Double(point.y) - radius
        let distance = hypot(dx, dy)
        let saturation = min(1, max(0, distance / radius))
        guard saturation > 0 else {
            return HSVColor(hue: 0, saturation: 0, brightness: brightness)
        }
        var angle = atan2(dy, dx)
        if angle < 0 { angle += 2 * .pi }
        let hue = angle / (2 * .pi)
        return HSVColor(hue: hue, saturation: saturation, brightness: brightness)
    }

    public func adjustingBrightness(by delta: Double) -> HSVColor {
        guard delta.isFinite else { return self }
        return HSVColor(hue: hue, saturation: saturation, brightness: brightness + delta)
    }

    private static func clampUnit(_ value: Double) -> Double {
        value.isFinite ? min(1, max(0, value)) : 0
    }
}
