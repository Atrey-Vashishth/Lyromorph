import SwiftUI
import AppKit
import LyromorphCore

public struct EdgeGlowSettingsPopover: View {
    @Binding public var config: EdgeGlowConfig

    public init(config: Binding<EdgeGlowConfig>) { _config = config }

    public var body: some View {
        EdgeGlowControlsView(config: $config)
            .padding(20)
            .frame(width: 360)
            .background(.regularMaterial)
    }
}

public struct EdgeGlowControlsView: View {
    @Binding public var config: EdgeGlowConfig

    public init(config: Binding<EdgeGlowConfig>) { _config = config }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Edge Glow", systemImage: "sparkles.rectangle.stack")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.88))
                Spacer()
                Toggle("Enabled", isOn: $config.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .accessibilityLabel("Enable edge glow")
            }
            Group {
                LabeledSlider(title: "Thickness", value: $config.thickness, range: 0...1)
                LabeledSlider(title: "Intensity", value: $config.intensity, range: 0...1.5)
                LabeledSlider(title: "Audio response", value: $config.audioReactivity, range: 0...1)
                LabeledSlider(title: "Flow speed", value: $config.speed, range: 0.2...3.0)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Animation").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                    Picker("Animation", selection: $config.animationStyle) {
                        Text("Flow").tag(EdgeGlowAnimationStyle.flowingGradient)
                        Text("Breathe").tag(EdgeGlowAnimationStyle.breathingPulse)
                        Text("Spectrum").tag(EdgeGlowAnimationStyle.spectrumWave)
                        Text("Aurora").tag(EdgeGlowAnimationStyle.auroraDrift)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .accessibilityLabel("Animation style")
                }

                Toggle("Use album artwork colors", isOn: Binding(
                    get: { if case .dynamicAlbumArt = config.colorMode { true } else { false } },
                    set: { dynamic in config.colorMode = dynamic ? .dynamicAlbumArt : .customGradient(Self.defaultGradient) }
                ))
                if case let .customGradient(colors) = config.colorMode {
                    HStack {
                        ForEach(Array(colors.prefix(3).enumerated()), id: \.offset) { index, color in
                            ColorPicker("Color \(index + 1)", selection: binding(for: index, colors: colors), supportsOpacity: false)
                                .labelsHidden()
                                .accessibilityLabel("Color \(index + 1)")
                        }
                        Button("Reset") { config.colorMode = .customGradient(Self.defaultGradient) }
                            .font(.system(size: 12))
                    }
                } else {
                    HStack(spacing: 10) {
                        ForEach(Self.presets, id: \.name) { preset in
                            Button(preset.name) { config.colorMode = .customGradient(preset.colors) }
                                .buttonStyle(.borderless)
                                .font(.system(size: 12))
                        }
                    }
                }
            }
            .disabled(!config.isEnabled)
            .opacity(config.isEnabled ? 1 : 0.5)
        }
    }

    private func binding(for index: Int, colors: [LyromorphCore.RGBColor]) -> Binding<Color> {
        Binding(
            get: { colors[index].swiftUIColor },
            set: { newValue in
                var updated = colors
                if let converted = NSColor(newValue).usingColorSpace(.sRGB) {
                    updated[index] = LyromorphCore.RGBColor(red: converted.redComponent, green: converted.greenComponent, blue: converted.blueComponent)
                    config.colorMode = .customGradient(updated)
                }
            }
        )
    }

    private static let defaultGradient = [
        LyromorphCore.RGBColor(red: 0.2, green: 0.5, blue: 1),
        LyromorphCore.RGBColor(red: 0.65, green: 0.25, blue: 0.9),
        LyromorphCore.RGBColor(red: 0.2, green: 0.85, blue: 0.8)
    ]
    private static let presets = [
        (name: "Ocean", colors: defaultGradient),
        (name: "Sunset", colors: [LyromorphCore.RGBColor(red: 1, green: 0.3, blue: 0.2), LyromorphCore.RGBColor(red: 0.8, green: 0.2, blue: 0.55)]),
        (name: "Ice", colors: [LyromorphCore.RGBColor(red: 0.65, green: 0.9, blue: 1), LyromorphCore.RGBColor(red: 0.35, green: 0.55, blue: 1)])
    ]
}

private struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                Spacer()
                Text(value, format: .number.precision(.fractionLength(2)))
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range)
                .labelsHidden()
                .accessibilityLabel(title)
                .accessibilityValue(Text(value, format: .number.precision(.fractionLength(2))))
        }
    }
}

#Preview("Glow Settings") {
    EdgeGlowSettingsPopover(config: .constant(EdgeGlowConfig()))
        .padding()
}
