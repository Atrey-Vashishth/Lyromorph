import SwiftUI
import LyromorphCore

public struct VisualSettingsPanel: View {
    @Binding public var settings: AppSettings
    public var embeddedInSettings: Bool
    public var onTestLyrics: @Sendable () -> Void
    public var onAdvancedSettings: @Sendable () -> Void

    @State private var selectedColorRole: ColorOverrideRole = .lyricText
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        settings: Binding<AppSettings>,
        embeddedInSettings: Bool = false,
        onTestLyrics: @escaping @Sendable () -> Void,
        onAdvancedSettings: @escaping @Sendable () -> Void
    ) {
        self._settings = settings
        self.embeddedInSettings = embeddedInSettings
        self.onTestLyrics = onTestLyrics
        self.onAdvancedSettings = onAdvancedSettings
    }

    public static func resetColors(in settings: inout AppSettings) {
        settings.autoSyncColors = true
        settings.lyricTextOverride = nil
        settings.highlightOverride = nil
        settings.secondaryTextOverride = nil
    }

    public static func resetTextScale(in settings: inout AppSettings) {
        settings.typography = TypographySettings(font: settings.typography.font, textScale: 1)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if !embeddedInSettings {
                    header
                }
                sectionCard { typographySection }
                sectionCard { colorsSection }
                sectionCard { displayTogglesSection }
                sectionCard { EdgeGlowControlsView(config: $settings.edgeGlow) }
                if !embeddedInSettings {
                    footerActions
                }
            }
            .padding(embeddedInSettings ? 8 : 16)
        }
        .frame(
            minWidth: embeddedInSettings ? nil : 332,
            idealWidth: embeddedInSettings ? nil : 364,
            maxWidth: embeddedInSettings ? .infinity : 420
        )
        .background(embeddedInSettings ? AnyShapeStyle(Color.clear) : AnyShapeStyle(.regularMaterial))
    }

    private func sectionCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.primary.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(.primary.opacity(0.09), lineWidth: 0.75)
            )
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.accentColor.opacity(0.16))
                    .frame(width: 28, height: 28)
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            Text("Visual Settings")
                .font(.system(size: 16, weight: .semibold))
            Spacer()
            Button("Test Lyrics", action: onTestLyrics)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .accessibilityLabel("Test Lyrics")
        }
        .padding(.bottom, 2)
    }

    private var typographySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Typography", systemImage: "textformat")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary.opacity(0.88))

            Picker("Font", selection: Binding(
                get: { settings.typography.font },
                set: { settings.typography = TypographySettings(font: $0, textScale: settings.typography.textScale) }
            )) {
                ForEach(LyricFontChoice.allCases, id: \.self) { choice in
                    Text(choice.displayName).tag(choice)
                }
            }
            .accessibilityLabel("Lyric font")

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text("Text Size")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((settings.typography.textScale * 100).rounded()))%")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.primary.opacity(0.85))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.primary.opacity(0.08)))
                    Button("Reset") {
                        Self.resetTextScale(in: &settings)
                    }
                    .buttonStyle(.borderless)
                    .font(.caption.weight(.medium))
                    .accessibilityLabel("Reset text size")
                }
                Slider(
                    value: Binding(
                        get: { settings.typography.textScale },
                        set: { settings.typography = TypographySettings(font: settings.typography.font, textScale: $0) }
                    ),
                    in: 0.75...1.5,
                    step: 0.05
                )
                .labelsHidden()
                .accessibilityLabel("Text size")
                .accessibilityValue("\(Int((settings.typography.textScale * 100).rounded())) percent")
            }
        }
    }

    private var colorsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Colors", systemImage: "paintpalette")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.88))
                Spacer()
                Button("Reset Colors") {
                    Self.resetColors(in: &settings)
                }
                .buttonStyle(.borderless)
                .font(.caption.weight(.medium))
                .accessibilityLabel("Reset Colors")
            }

            Toggle("Auto Sync with Album Art", isOn: $settings.autoSyncColors)

            Picker("Color Role", selection: $selectedColorRole) {
                ForEach(ColorOverrideRole.allCases, id: \.self) { role in
                    Text(role.title).tag(role)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("Color override role")

            HSVColorWheel(
                color: colorBinding(for: selectedColorRole),
                label: selectedColorRole.title
            )
            .opacity(settings.autoSyncColors ? 0.78 : 1)
            if settings.autoSyncColors {
                Text("Dragging the wheel switches Auto Sync off and saves a custom color.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var displayTogglesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Playback Visuals", systemImage: "sparkles.tv")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary.opacity(0.88))
            Picker("Background", selection: Binding(
                get: { settings.backgroundMode },
                set: { newMode in
                    settings.backgroundMode = newMode
                    settings.backdropMode = newMode == .pureBlack ? .pureBlack : .ambientCanvas
                }
            )) {
                ForEach(BackgroundMode.allCases, id: \.self) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .accessibilityLabel("Background mode")
            Toggle("Show Clock", isOn: $settings.showsClock)
            Toggle("Pause Ambient Motion", isOn: $settings.ambientMotionPaused)
                .disabled(reduceMotion)
            if reduceMotion {
                Text("Ambient motion is paused by macOS Reduce Motion settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var footerActions: some View {
        HStack {
            Button(action: onAdvancedSettings) {
                Label("Advanced Settings…", systemImage: "gearshape")
                    .font(.caption.weight(.medium))
            }
            .buttonStyle(.link)
            .accessibilityLabel("Open Advanced Settings")
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private func colorBinding(for role: ColorOverrideRole) -> Binding<HSVColor> {
        Binding(
            get: {
                let current: LyromorphCore.RGBColor
                switch role {
                case .lyricText:
                    current = settings.lyricTextOverride ?? ColorPalette.fallback.primary
                case .highlight:
                    current = settings.highlightOverride ?? ColorPalette.fallback.highlight
                case .secondaryText:
                    current = settings.secondaryTextOverride ?? ColorPalette.fallback.secondary
                }
                return HSVColor(rgb: current)
            },
            set: { newHSV in
                settings.autoSyncColors = false
                let rgb = newHSV.rgb
                switch role {
                case .lyricText:
                    settings.lyricTextOverride = rgb
                case .highlight:
                    settings.highlightOverride = rgb
                case .secondaryText:
                    settings.secondaryTextOverride = rgb
                }
            }
        )
    }
}

private enum ColorOverrideRole: String, CaseIterable, Hashable {
    case lyricText
    case highlight
    case secondaryText

    var title: String {
        switch self {
        case .lyricText: "Lyric Text"
        case .highlight: "Highlight"
        case .secondaryText: "Secondary"
        }
    }
}
