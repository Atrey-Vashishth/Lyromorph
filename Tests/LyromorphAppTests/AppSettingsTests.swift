import XCTest
@testable import Lyromorph
import LyromorphCore

@MainActor
final class AppSettingsTests: XCTestCase {
    func testStoredSettingsLoadFromCurrentDefaults() throws {
        let suiteName = "LyromorphAppSettingsTests"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let expected = AppSettings(selectedTheme: .messagesMap, showDockIcon: true)
        defaults.set(try JSONEncoder().encode(expected), forKey: "AppSettings.v1")

        let settings = AppModel.loadSettings(defaults: defaults)

        XCTAssertEqual(settings.selectedTheme, .messagesMap)
        XCTAssertTrue(settings.showDockIcon)
    }

    func testLegacySettingsMigrateToLyromorph() throws {
        let defaults = UserDefaults(suiteName: "LyromorphMigrationTests")!
        defaults.removePersistentDomain(forName: "LyromorphMigrationTests")
        defer { defaults.removePersistentDomain(forName: "LyromorphMigrationTests") }
        let legacy = UserDefaults(suiteName: "LuminaMigrationTests")!
        legacy.removePersistentDomain(forName: "LuminaMigrationTests")
        defer { legacy.removePersistentDomain(forName: "LuminaMigrationTests") }
        let expected = AppSettings(selectedTheme: .messagesMap, showDockIcon: true)
        legacy.set(try JSONEncoder().encode(expected), forKey: "AppSettings.v1")

        let settings = AppModel.loadSettings(defaults: defaults, legacyDefaults: legacy)

        XCTAssertEqual(settings.selectedTheme, .messagesMap)
        XCTAssertTrue(settings.showDockIcon)
        XCTAssertNotNil(defaults.data(forKey: "AppSettings.v1"))
    }
}
