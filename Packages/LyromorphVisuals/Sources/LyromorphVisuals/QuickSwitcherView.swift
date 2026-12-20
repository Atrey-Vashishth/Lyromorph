import SwiftUI
import LyromorphCore

public struct QuickSwitcherView: View {
    public var profiles: [SceneProfile]
    public var onSelectProfile: (SceneProfile) -> Void
    public var onSelectTheme: (VisualizerThemeKind) -> Void
    public var onDismiss: () -> Void

    @State private var query = ""
    @State private var selectedIndex = 0
    @FocusState private var searchFocused: Bool

    public init(
        profiles: [SceneProfile],
        onSelectProfile: @escaping (SceneProfile) -> Void,
        onSelectTheme: @escaping (VisualizerThemeKind) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.profiles = profiles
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
                    .foregroundStyle(.secondary)
                TextField("Jump to scene profile or theme…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .medium))
                    .focused($searchFocused)
                    .onSubmit { commitSelection() }
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
                Button("Esc") { onDismiss() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            Divider()

            if results.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("No matching scenes or themes")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
                                rowButton(item: item, isSelected: index == selectedIndex)
                                    .id(item.id)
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
        }
        .frame(minWidth: 460, idealWidth: 540, minHeight: 340, idealHeight: 420)
        .background(.ultraThinMaterial)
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

    private func rowButton(item: QuickSwitcherItem, isSelected: Bool) -> some View {
        Button {
            activate(item)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.kind == .profile ? "rectangle.stack.badge.play" : "sparkles")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(item.kind == .profile ? Color.accentColor : Color.secondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(item.subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(item.kind == .profile ? "Scene" : "Theme")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(.primary.opacity(0.08)))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
