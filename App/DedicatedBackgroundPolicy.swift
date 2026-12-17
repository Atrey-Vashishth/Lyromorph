import LyromorphCore

enum DedicatedBackgroundPolicy {
    static func background(isClockOnly: Bool, palette: ColorPalette) -> RGBColor {
        isClockOnly ? RGBColor(red: 0, green: 0, blue: 0, opacity: 1) : palette.deepBackground
    }
}
