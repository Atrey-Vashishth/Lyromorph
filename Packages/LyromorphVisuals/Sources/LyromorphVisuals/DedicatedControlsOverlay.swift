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

    var body: some View {
        Menu {
            ForEach(DisplayMode.allCases, id: \.self) { mode in
                Button(Self.title(for: mode)) { onSelect(mode) }
            }
        } label: {
            Label("Display", systemImage: "display.2")
        }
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

struct DedicatedControlsOverlay: View {
    let displayMode: DisplayMode
    let onDisplayModeSelected: @Sendable (DisplayMode) -> Void
    let onThemeSelected: @Sendable (VisualizerThemeKind) -> Void

    var body: some View {
        HStack(spacing: 14) {
            Menu {
                ForEach(PresentationCatalog.availableSections, id: \.id) { section in
                    Section(section.title) {
                        ForEach(section.themes, id: \.self) { theme in
                            Button(theme.displayName) { onThemeSelected(theme) }
                        }
                    }
                }
            } label: {
                Label("Theme", systemImage: "rectangle.3.group")
            }
            DisplayModeMenu(selection: displayMode, onSelect: onDisplayModeSelected)
        }
        .font(.system(size: 14, weight: .medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.12)))
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
}
