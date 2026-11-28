import AppKit

let size = NSSize(width: 1024, height: 1024)
guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size.width),
    pixelsHigh: Int(size.height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else { fatalError("Could not create icon bitmap") }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

let background = NSGradient(colors: [
    NSColor(red: 0.005, green: 0.008, blue: 0.02, alpha: 1),
    NSColor(red: 0.07, green: 0.035, blue: 0.16, alpha: 1)
])!
let outer = NSBezierPath(roundedRect: NSRect(x: 20, y: 20, width: 984, height: 984), xRadius: 220, yRadius: 220)
outer.addClip()
background.draw(in: outer, angle: -42)

let glow = NSShadow()
glow.shadowBlurRadius = 34
glow.shadowColor = NSColor(red: 0.16, green: 0.7, blue: 1, alpha: 0.75)
glow.shadowOffset = .zero
glow.set()
let border = NSBezierPath(roundedRect: NSRect(x: 62, y: 62, width: 900, height: 900), xRadius: 190, yRadius: 190)
border.lineWidth = 16
NSColor(red: 0.2, green: 0.72, blue: 1, alpha: 0.85).setStroke()
border.stroke()
NSShadow().set()
NSColor.white.withAlphaComponent(0.22).setStroke()
border.lineWidth = 4
border.stroke()

let heights: [CGFloat] = [170, 300, 450, 300, 170]
let colors = [
    NSColor(red: 0.2, green: 0.75, blue: 1, alpha: 1),
    NSColor(red: 0.35, green: 0.55, blue: 1, alpha: 1),
    NSColor(red: 0.62, green: 0.35, blue: 0.95, alpha: 1),
    NSColor(red: 0.8, green: 0.3, blue: 0.75, alpha: 1),
    NSColor(red: 0.95, green: 0.42, blue: 0.55, alpha: 1)
]
let barWidth: CGFloat = 84
let spacing: CGFloat = 42
let totalWidth = barWidth * 5 + spacing * 4
let startX = (size.width - totalWidth) / 2
for (index, height) in heights.enumerated() {
    let x = startX + CGFloat(index) * (barWidth + spacing)
    let y = (size.height - height) / 2
    let bar = NSBezierPath(roundedRect: NSRect(x: x, y: y, width: barWidth, height: height), xRadius: 36, yRadius: 36)
    colors[index].setFill()
    bar.fill()
}

NSGraphicsContext.restoreGraphicsState()
guard let data = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode icon")
}
let output = URL(fileURLWithPath: "App/Resources/AppIcon.png")
try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
try data.write(to: output)
print(output.path)
