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
                    Image(systemName: "sparkles")
                    Text(ticker)
                }
            } else {
                Image(systemName: "sparkles")
                    .accessibilityLabel("Lyromorph")
            }
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(model: model)
        }
    }
}
