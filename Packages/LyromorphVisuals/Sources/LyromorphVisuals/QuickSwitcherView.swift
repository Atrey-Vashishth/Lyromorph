import SwiftUI
import LyromorphCore

public struct QuickSwitcherView: View {
    public var profiles: [SceneProfile]
    public var activeTheme: VisualizerThemeKind?
    public var onSelectProfile: (SceneProfile) -> Void
    public var onSelectTheme: (VisualizerThemeKind) -> Void
    public var onDismiss: () -> Void

    @State private var query = ""
    @State private var selectedIndex = 0
    @State private var hoveredID: String?
    @FocusState private var searchFocused: Bool

    public init(
        profiles: [SceneProfile],
        activeTheme: VisualizerThemeKind? = nil,
        onSelectProfile: @escaping (SceneProfile) -> Void,
        onSelectTheme: @escaping (VisualizerThemeKind) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.profiles = profiles
        self.activeTheme = activeTheme
        self.onSelectProfile = onSelectProfile
        self.onSelectTheme = onSelectTheme
        self.onDismiss = onDismiss
    }

    private var results: [QuickSwitcherItem] {
        QuickSwitcherSearch.search(query: query, profiles: profiles)
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.62))
                TextField("Jump to scene profile or style…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .focused($searchFocused)
                    .accessibilityLabel("Search scene profiles and styles")
                    .onSubmit { commitSelection() }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.white.opacity(0.55))
                            .frame(width: 28, height: 28)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Clear search")
                    .accessibilityLabel("Clear search")
                }
                Button("Esc") { onDismiss() }
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.78))
                    .padding(.horizontal, 10)
                    .frame(minHeight: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(.white.opacity(0.1))
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6))
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Close Quick Switcher")
                    .help("Close Quick Switcher")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            Divider().overlay(.white.opacity(0.1))

            if results.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.white.opacity(0.45))
                    Text("No matching scenes or styles")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.62))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                                rowButton(
                                    item: item,
                                    isSelected: index == selectedIndex,
                                    isHovered: hoveredID == item.id
                                )
                                .id(item.id)
                                .onHover { inside in
                                    hoveredID = inside ? item.id : (hoveredID == item.id ? nil : hoveredID)
                                }
                            }
                        }
                        .padding(8)
                    }
                    .onChange(of: selectedIndex) { _, newIndex in
                        guard newIndex >= 0, newIndex < results.count else { return }
                        proxy.scrollTo(results[newIndex].id, anchor: .center)
                    }
                }
            }

            Divider().overlay(.white.opacity(0.1))

            HStack(spacing: 14) {
                legendItem(keys: "↑↓", label: "Navigate")
                legendItem(keys: "↵", label: "Apply")
                legendItem(keys: "Esc", label: "Close")
                Spacer()
                Text("\(results.count) results")
                    .font(.system(size: 11, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.45))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.black.opacity(0.22))
            .accessibilityHidden(true)
        }
        .frame(minWidth: 460, idealWidth: 540, minHeight: 340, idealHeight: 420)
        .background(
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Color(red: 0.055, green: 0.055, blue: 0.06).opacity(0.88)
            }
        )
        .environment(\.colorScheme, .dark)
        .onAppear { searchFocused = true }
        .onChange(of: query) { _, _ in selectedIndex = 0 }
        .onKeyPress(.upArrow) {
            moveSelection(delta: -1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveSelection(delta: 1)
            return .handled
        }
        .onKeyPress(.return) {
            commitSelection()
            return .handled
        }
    }

    private func legendItem(keys: String, label: String) -> some View {
        HStack(spacing: 4) {
            Text(keys)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.75))
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(.white.opacity(0.1))
                )
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.5))
        }
    }

    private func rowButton(item: QuickSwitcherItem, isSelected: Bool, isHovered: Bool) -> some View {
        let isActiveTheme = item.kind == .theme && item.theme != nil && item.theme == activeTheme
        return Button {
            activate(item)
        } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(isSelected ? Color.accentColor : Color.clear)
                    .frame(width: 3, height: 22)

                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(item.kind == .profile ? Color.accentColor.opacity(0.18) : .white.opacity(0.08))
                        .frame(width: 28, height: 28)
                    Image(systemName: item.kind == .profile ? "rectangle.stack.badge.play" : "sparkles")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(item.kind == .profile ? Color.accentColor : .white.opacity(0.78))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                    Text(item.subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if isActiveTheme {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .accessibilityLabel("Active style")
                }

                Text(item.kind == .profile ? "Scene" : "Style")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(.white.opacity(0.09)))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.2) : (isHovered ? .white.opacity(0.07) : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected || isActiveTheme ? [.isSelected] : [])
    }

    private func moveSelection(delta: Int) {
        guard !results.isEmpty else { return }
        let count = results.count
        selectedIndex = (selectedIndex + delta + count) % count
    }

    private func commitSelection() {
        guard !results.isEmpty else { return }
        let clamped = min(results.count - 1, max(0, selectedIndex))
        activate(results[clamped])
    }

    private func activate(_ item: QuickSwitcherItem) {
        if let profile = item.profile {
            onSelectProfile(profile)
        } else if let theme = item.theme {
            onSelectTheme(theme)
        }
        onDismiss()
    }
}
