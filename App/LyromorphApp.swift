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
        MenuBarExtra("Lyromorph", systemImage: "sparkles") {
            MenuBarContentView(model: model)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(model: model)
        }
    }
}
