import SwiftUI

@main
struct LyromorphApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra("Lyromorph", systemImage: "sparkles") {
            MenuBarContentView(model: model)
                .task { await model.start() }
        }
        .menuBarExtraStyle(.menu)

        WindowGroup("Lyromorph") {
            MenuBarContentView(model: model)
                .task { await model.start() }
                .frame(minWidth: 300, minHeight: 480)
        }
        .defaultSize(width: 320, height: 540)

        Settings {
            SettingsView(model: model)
        }
    }
}
