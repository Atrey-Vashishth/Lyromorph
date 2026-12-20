import XCTest
@testable import LyromorphCore

final class PresentationCatalogTests: XCTestCase {
    func testCatalogHasFourClassicAndFortyTwoNewStyles() {
        XCTAssertEqual(VisualizerThemeKind.allCases.count, 46)
        XCTAssertEqual(Set(VisualizerThemeKind.allCases.map(\.rawValue)).count, 46)
        XCTAssertEqual(PresentationCatalog.classicThemes.count, 4)
        XCTAssertEqual(PresentationCatalog.newThemes.count, 42)
        XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .wordLayouts }.count, 9)
        XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .stretchAndImpact }.count, 5)
        XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .cameraAndLens }.count, 7)
        XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .layersAndDepth }.count, 7)
        XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .paperAndPrint }.count, 5)
        XCTAssertEqual(PresentationCatalog.newThemes.map(\.family).filter { $0 == .interfacesAndScenes }.count, 9)
        XCTAssertNotEqual(VisualizerThemeKind.constellation, .styleConstellation)
    }

    func testAvailableSectionsExposeCompletedFamilies() {
        XCTAssertEqual(PresentationCatalog.availableSections.map(\.id), [
            "classic", "wordLayouts", "stretchAndImpact", "cameraAndLens", "layersAndDepth", "paperAndPrint",
            "interfacesAndScenes"
        ])
        XCTAssertEqual(
            PresentationCatalog.availableSections.flatMap(\.themes),
            PresentationCatalog.classicThemes + [
                .styleShip, .styleVisual, .styleScatter, .styleReel, .styleMosaic, .styleSlant,
                .styleStrip, .styleBranches, .styleHalo,
                .styleElastic, .styleStomp, .styleWarp, .styleRecoil, .styleFlex,
                .styleFisheye, .styleFisheyeVisual, .styleGlide, .styleIris, .styleFollowFocus, .styleConstellation,
                .styleReticle,
                .styleEcho, .stylePrism, .styleHinge, .styleTorque, .styleRush,
                .styleCodestyle, .styleCodestyleVisual,
                .styleBroadside, .styleTypeset, .styleClippings, .styleSilverType, .styleHighlighter,
                .stylePortal, .styleStoryboard, .styleScript, .styleCutscene,
                .styleNativeDesign, .styleNativeDesignNotes, .styleNativeDesignMail,
                .styleNativeDesignNotifications, .styleAmbientLockScreen
            ]
        )
    }

    func testCatalogOrdersThemesAndSections() {
        XCTAssertEqual(PresentationCatalog.classicThemes, [
            .constellation, .kineticTypography, .messagesMap, .minimalCanvas
        ])
        XCTAssertEqual(PresentationCatalog.newThemes, [
            .styleShip, .styleVisual, .styleScatter, .styleReel, .styleMosaic, .styleSlant,
            .styleStrip, .styleBranches, .styleHalo,
            .styleElastic, .styleStomp, .styleWarp, .styleRecoil, .styleFlex,
            .styleFisheye, .styleFisheyeVisual, .styleGlide, .styleIris, .styleFollowFocus, .styleConstellation,
            .styleReticle,
            .styleEcho, .stylePrism, .styleHinge, .styleTorque, .styleRush,
            .styleCodestyle, .styleCodestyleVisual,
            .styleBroadside, .styleTypeset, .styleClippings, .styleSilverType, .styleHighlighter,
            .stylePortal, .styleStoryboard, .styleScript, .styleCutscene,
            .styleNativeDesign, .styleNativeDesignNotes, .styleNativeDesignMail,
            .styleNativeDesignNotifications, .styleAmbientLockScreen
        ])
        XCTAssertEqual(PresentationCatalog.allSections.map(\.id), [
            "classic", "wordLayouts", "stretchAndImpact", "cameraAndLens",
            "layersAndDepth", "paperAndPrint", "interfacesAndScenes"
        ])
        XCTAssertEqual(PresentationCatalog.allSections.map(\.title), [
            "Classic", "Word Layouts", "Stretch & Impact", "Camera & Lens",
            "Layers & Depth", "Paper & Print", "Interfaces & Scenes"
        ])
        XCTAssertEqual(
            PresentationCatalog.allSections.flatMap(\.themes),
            PresentationCatalog.classicThemes + PresentationCatalog.newThemes
        )
        for section in PresentationCatalog.allSections.dropFirst() {
            let family = LyricPresentationFamily(rawValue: section.id)
            XCTAssertNotNil(family)
            XCTAssertTrue(section.themes.allSatisfy { $0.family == family })
        }
    }

    func testThemeIdentifiersAndSettingsRoundTrip() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        for theme in VisualizerThemeKind.allCases {
            let themeData = try encoder.encode(theme)
            XCTAssertEqual(try decoder.decode(VisualizerThemeKind.self, from: themeData), theme)

            let settingsData = try encoder.encode(AppSettings(selectedTheme: theme))
            let settings = try decoder.decode(AppSettings.self, from: settingsData)
            XCTAssertEqual(settings.selectedTheme, theme)
        }
    }
}
