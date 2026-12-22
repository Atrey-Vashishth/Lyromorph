import SwiftUI

@main
struct LyromorphApp: App {
    @State private(set) var model: AppModel

    init() {
        self.init(model: AppModel())
    }

    init(model: AppModel) {
        _model = State(initialValue: model)
        Task { await model.start() }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(model: model)
        } label: {
            if let ticker = model.activeMenuBarTicker {
                HStack(spacing: 4) {
                    if model.settings.notificationToast.showMenuBarWaveform && model.isPlaying {
                        menuBarWaveform
                    } else {
                        Image(systemName: "sparkles")
                    }
                    Text(ticker)
                }
            } else if model.settings.notificationToast.showMenuBarWaveform && model.isPlaying {
                menuBarWaveform
                    .accessibilityLabel("Lyromorph")
            } else {
                Image(systemName: "sparkles")
                    .accessibilityLabel("Lyromorph")
            }
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(model: model)
                .onOpenURL { _ = model.handleDeepLink($0) }
        }
    }

    private var menuBarWaveform: some View {
        HStack(alignment: .center, spacing: 1.5) {
            ForEach(0..<4, id: \.self) { index in
                let level = index < model.menuBarWaveformLevels.count ? model.menuBarWaveformLevels[index] : 0.3
                Capsule(style: .continuous)
                    .fill(.primary)
                    .frame(width: 2, height: max(3, min(14, 3 + level * 11)))
            }
        }
        .frame(height: 14)
    }
}
