import SwiftUI
import LyromorphCore

public struct VisualSettingsPanel: View {
    @Binding public var settings: AppSettings
    public var onTestLyrics: @Sendable () -> Void
    public var onAdvancedSettings: @Sendable () -> Void

    @State private var selectedColorRole: ColorOverrideRole = .lyricText

    public init(
        settings: Binding<AppSettings>,
        onTestLyrics: @escaping @Sendable () -> Void,
        onAdvancedSettings: @escaping @Sendable () -> Void
    ) {
        self._settings = settings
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
            VStack(alignment: .leading, spacing: 18) {
                header
                typographySection
                Divider()
                colorsSection
                Divider()
                displayTogglesSection
                Divider()
                EdgeGlowControlsView(config: $settings.edgeGlow)
                Divider()
                footerActions
            }
            .padding(18)
        }
        .frame(minWidth: 320, idealWidth: 356, maxWidth: 420)
        .background(.regularMaterial)
    }

    private var header: some View {
        HStack {
            Label("Visual Settings", systemImage: "slider.horizontal.3")
                .font(.system(size: 16, weight: .semibold))
            Spacer()
            Button("Test Lyrics", action: onTestLyrics)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .accessibilityLabel("Test Lyrics")
        }
    }

    private var typographySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Typography")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            Picker("Font", selection: Binding(
                get: { settings.typography.font },
                set: { settings.typography = TypographySettings(font: $0, textScale: settings.typography.textScale) }
            )) {
                ForEach(LyricFontChoice.allCases, id: \.self) { choice in
                    Text(choice.displayName).tag(choice)
                }
            }
            .accessibilityLabel("Lyric font")

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Text Size")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int((settings.typography.textScale * 100).rounded()))%")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Button("Reset") {
                        Self.resetTextScale(in: &settings)
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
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
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Colors")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Reset Colors") {
                    Self.resetColors(in: &settings)
                }
                .buttonStyle(.borderless)
                .font(.caption)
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
            .opacity(settings.autoSyncColors ? 0.75 : 1)
        }
    }

    private var displayTogglesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Playback Visuals")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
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
        }
    }

    private var footerActions: some View {
        HStack {
            Button("Advanced Settings…", action: onAdvancedSettings)
                .buttonStyle(.link)
                .accessibilityLabel("Open Advanced Settings")
            Spacer()
        }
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
