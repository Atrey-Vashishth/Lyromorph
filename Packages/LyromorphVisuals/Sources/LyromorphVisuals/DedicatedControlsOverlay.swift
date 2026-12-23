import SwiftUI
import LyromorphCore

enum DedicatedControlsPolicy {
    static func usesSharedOverlay(for theme: VisualizerThemeKind) -> Bool {
        theme != .minimalCanvas
    }
}

struct DisplayModeMenu: View {
    let selection: DisplayMode
    let onSelect: @Sendable (DisplayMode) -> Void
    @State private var isHovered = false

    var body: some View {
        Menu {
            ForEach(DisplayMode.allCases, id: \.self) { mode in
                Button {
                    onSelect(mode)
                } label: {
                    if selection == mode {
                        Label(Self.title(for: mode), systemImage: "checkmark")
                    } else {
                        Text(Self.title(for: mode))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "display.2")
                    .font(.system(size: 12, weight: .semibold))
                Text(Self.title(for: selection))
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .foregroundStyle(.white.opacity(0.92))
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .background(
                Capsule(style: .continuous)
                    .fill(.white.opacity(isHovered ? 0.14 : 0.08))
            )
            .contentShape(Capsule())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { isHovered = $0 }
        .help("Choose display mode")
        .accessibilityLabel("Display")
        .accessibilityValue(Self.title(for: selection))
    }

    static func title(for mode: DisplayMode) -> String {
        switch mode {
        case .single: "Single"
        case .mirrored: "Mirror"
        case .split: "Split"
        }
    }
}

struct DedicatedControlsOverlay: View, Equatable {
    nonisolated static func == (lhs: DedicatedControlsOverlay, rhs: DedicatedControlsOverlay) -> Bool {
        lhs.displayMode == rhs.displayMode && lhs.activeTheme == rhs.activeTheme
    }

    let displayMode: DisplayMode
    var activeTheme: VisualizerThemeKind?
    let onDisplayModeSelected: @Sendable (DisplayMode) -> Void
    let onThemeSelected: @Sendable (VisualizerThemeKind) -> Void
    @State private var themeHovered = false

    var body: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach(PresentationCatalog.availableSections, id: \.id) { section in
                    Section(section.title) {
                        ForEach(section.themes, id: \.self) { theme in
                            Button {
                                onThemeSelected(theme)
                            } label: {
                                if activeTheme == theme {
                                    Label(theme.displayName, systemImage: "checkmark")
                                } else {
                                    Text(theme.displayName)
                                }
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text(activeTheme?.displayName ?? "Theme")
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .foregroundStyle(.white.opacity(0.95))
                .padding(.horizontal, 12)
                .frame(minHeight: 32)
                .background(
                    Capsule(style: .continuous)
                        .fill(.white.opacity(themeHovered ? 0.14 : 0.08))
                )
                .contentShape(Capsule())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .onHover { themeHovered = $0 }
            .help("Choose lyric visualization style")
            .accessibilityLabel("Theme")
            .accessibilityValue(activeTheme?.displayName ?? "")

            Divider()
                .frame(height: 18)
                .overlay(.white.opacity(0.14))

            DisplayModeMenu(selection: displayMode, onSelect: onDisplayModeSelected)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            ZStack {
                Capsule(style: .continuous).fill(.ultraThinMaterial)
                Capsule(style: .continuous).fill(Color.black.opacity(0.45))
            }
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 0.75)
        )
        .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .environment(\.colorScheme, .dark)
    }
}
