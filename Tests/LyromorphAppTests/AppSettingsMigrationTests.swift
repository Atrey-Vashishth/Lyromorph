import XCTest
@testable import Lyromorph
import LuminaCore

@MainActor
final class AppSettingsMigrationTests: XCTestCase {
    func testLegacySettingsMigrateToLyromorph() throws {
        let defaults = UserDefaults(suiteName: "LyromorphMigrationTests")!
        defaults.removePersistentDomain(forName: "LyromorphMigrationTests")
        let legacy = UserDefaults(suiteName: "LuminaMigrationTests")!
        legacy.removePersistentDomain(forName: "LuminaMigrationTests")
        let expected = AppSettings(selectedTheme: .messagesMap, showDockIcon: true)
        legacy.set(try JSONEncoder().encode(expected), forKey: "AppSettings.v1")

        let settings = AppModel.loadSettings(defaults: defaults, legacyDefaults: legacy)

        XCTAssertEqual(settings.selectedTheme, .messagesMap)
        XCTAssertTrue(settings.showDockIcon)
        XCTAssertNotNil(defaults.data(forKey: "AppSettings.v1"))
    }
}
