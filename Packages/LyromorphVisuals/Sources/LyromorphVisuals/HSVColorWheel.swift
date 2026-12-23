import SwiftUI
import LyromorphCore

public struct HSVColorWheel: View {
    @Binding public var color: HSVColor
    public var label: String
    public var wheelDiameter: CGFloat

    @State private var hexInput: String = ""

    public init(
        color: Binding<HSVColor>,
        label: String = "Color",
        wheelDiameter: CGFloat = 132
    ) {
        self._color = color
        self.label = label
        self.wheelDiameter = wheelDiameter
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                wheelView
                    .frame(width: wheelDiameter, height: wheelDiameter)

                VStack(alignment: .leading, spacing: 8) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(color.rgb.swiftUIColor)
                        .frame(height: 28)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(.primary.opacity(0.24), lineWidth: 1)
                        )
                        .accessibilityLabel("\(label) preview \(color.hexString)")

                    HStack(spacing: 6) {
                        Text("Hex")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        TextField("#FFFFFF", text: $hexInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11, design: .monospaced))
                            .accessibilityLabel("\(label) hex value")
                            .onSubmit {
                                if let parsed = HSVColor(hex: hexInput) {
                                    color = parsed
                                } else {
                                    hexInput = color.hexString
                                }
                            }
                    }

                    HStack(spacing: 4) {
                        ForEach(Self.swatches, id: \.name) { swatch in
                            Button {
                                color = HSVColor(rgb: swatch.color)
                            } label: {
                                Circle()
                                    .fill(swatch.color.swiftUIColor)
                                    .frame(width: 20, height: 20)
                                    .overlay(Circle().stroke(.primary.opacity(0.28), lineWidth: 1))
                                    .frame(width: 28, height: 28)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(swatch.name) preset for \(label)")
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                sliderRow(title: "Brightness", value: Binding(
                    get: { color.brightness },
                    set: { color = HSVColor(hue: color.hue, saturation: color.saturation, brightness: $0) }
                ), displayValue: "\(Int((color.brightness * 100).rounded()))%")

                sliderRow(title: "Hue", value: Binding(
                    get: { color.hue },
                    set: { color = HSVColor(hue: $0, saturation: color.saturation, brightness: color.brightness) }
                ), displayValue: "\(Int((color.hue * 360).rounded()))°")

                sliderRow(title: "Saturation", value: Binding(
                    get: { color.saturation },
                    set: { color = HSVColor(hue: color.hue, saturation: $0, brightness: color.brightness) }
                ), displayValue: "\(Int((color.saturation * 100).rounded()))%")
            }
        }
        .onAppear { hexInput = color.hexString }
        .onChange(of: color) { _, newValue in
            hexInput = newValue.hexString
        }
    }

    private var wheelView: some View {
        let radius = Double(wheelDiameter / 2)
        let angle = color.hue * 2 * .pi
        let markerX = radius + cos(angle) * color.saturation * radius
        let markerY = radius + sin(angle) * color.saturation * radius

        return ZStack {
            Circle()
                .fill(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color(hue: 0, saturation: 1, brightness: color.brightness),
                            Color(hue: 1.0 / 6.0, saturation: 1, brightness: color.brightness),
                            Color(hue: 2.0 / 6.0, saturation: 1, brightness: color.brightness),
                            Color(hue: 3.0 / 6.0, saturation: 1, brightness: color.brightness),
                            Color(hue: 4.0 / 6.0, saturation: 1, brightness: color.brightness),
                            Color(hue: 5.0 / 6.0, saturation: 1, brightness: color.brightness),
                            Color(hue: 1, saturation: 1, brightness: color.brightness)
                        ]),
                        center: .center
                    )
                )
                .overlay(
                    RadialGradient(
                        colors: [Color(white: color.brightness), .clear],
                        center: .center,
                        startRadius: 0,
                        endRadius: wheelDiameter / 2
                    )
                    .clipShape(Circle())
                )
                .overlay(Circle().stroke(.primary.opacity(0.24), lineWidth: 1))

            Circle()
                .fill(color.rgb.swiftUIColor)
                .frame(width: 14, height: 14)
                .overlay(Circle().stroke(.white, lineWidth: 2))
                .shadow(radius: 2)
                .position(x: markerX, y: markerY)
                .allowsHitTesting(false)
        }
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    color = HSVColor.fromWheelPoint(
                        value.location,
                        radius: radius,
                        brightness: color.brightness
                    )
                }
        )
        .focusable()
        .onKeyPress { press in
            switch press.key {
            case .upArrow:
                color = color.adjustingBrightness(by: 0.05)
                return .handled
            case .downArrow:
                color = color.adjustingBrightness(by: -0.05)
                return .handled
            case .leftArrow:
                let nextHue = (color.hue - 0.03).truncatingRemainder(dividingBy: 1)
                color = HSVColor(hue: nextHue < 0 ? nextHue + 1 : nextHue, saturation: max(0.1, color.saturation), brightness: color.brightness)
                return .handled
            case .rightArrow:
                let nextHue = (color.hue + 0.03).truncatingRemainder(dividingBy: 1)
                color = HSVColor(hue: nextHue, saturation: max(0.1, color.saturation), brightness: color.brightness)
                return .handled
            default:
                return .ignored
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(label) color wheel")
        .accessibilityValue(color.hexString)
        .accessibilityHint("Drag to choose hue and saturation, or use arrow keys to adjust hue and brightness.")
    }

    private func sliderRow(title: String, value: Binding<Double>, displayValue: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(displayValue)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: 0...1)
                .labelsHidden()
                .accessibilityLabel("\(label) \(title)")
                .accessibilityValue(displayValue)
        }
    }

    private static let swatches: [(name: String, color: LyromorphCore.RGBColor)] = [
        ("White", LyromorphCore.RGBColor(red: 1, green: 1, blue: 1)),
        ("Cyan", LyromorphCore.RGBColor(red: 0.2, green: 0.85, blue: 0.95)),
        ("Coral", LyromorphCore.RGBColor(red: 1, green: 0.42, blue: 0.32)),
        ("Violet", LyromorphCore.RGBColor(red: 0.68, green: 0.35, blue: 1)),
        ("Gold", LyromorphCore.RGBColor(red: 1, green: 0.82, blue: 0.25))
    ]
}
