import XCTest
@testable import LyromorphCore

final class DisplayConfigurationTests: XCTestCase {
    private let builtIn = DisplayDescriptor(
        id: "builtin-uuid",
        name: "Built-in Retina Display",
        isMain: true,
        isBuiltIn: true,
        frameWidth: 1_512,
        frameHeight: 982,
        safeArea: .zero
    )
    private let externalA = DisplayDescriptor(
        id: "ext-a-uuid",
        name: "Studio Display",
        isMain: false,
        isBuiltIn: false,
        frameWidth: 2_560,
        frameHeight: 1_440,
        safeArea: .zero
    )
    private let externalB = DisplayDescriptor(
        id: "ext-b-uuid",
        name: "Studio Display",
        isMain: false,
        isBuiltIn: false,
        frameWidth: 1_440,
        frameHeight: 2_560,
        safeArea: .zero
    )

    func testDisplayLabelerDisambiguatesDuplicateNamesInOrder() {
        let labels = DisplayLabeler.labels(for: [builtIn, externalA, externalB])
        XCTAssertEqual(labels["builtin-uuid"], "Built-in Retina Display")
        XCTAssertEqual(labels["ext-a-uuid"], "Studio Display (1)")
        XCTAssertEqual(labels["ext-b-uuid"], "Studio Display (2)")
    }

    func testSafeAreaComputesNotchExclusionAndFallbackAndPortraitFlag() {
        let notched = DisplaySafeArea.from(
            frameWidth: 1_512,
            frameHeight: 982,
            safeAreaInsets: (top: 32, bottom: 0, leading: 0, trailing: 0),
            auxiliaryTopLeftWidth: 656,
            auxiliaryTopRightWidth: 656,
            backingScale: 2
        )
        XCTAssertEqual(notched.top, 32, accuracy: 0.001)
        XCTAssertEqual(notched.topExclusionWidth, 200, accuracy: 0.001)
        XCTAssertEqual(notched.backingScale, 2, accuracy: 0.001)
        XCTAssertFalse(notched.isPortrait)

        let fallbackNoAux = DisplaySafeArea.from(
            frameWidth: 1_512,
            frameHeight: 982,
            safeAreaInsets: (top: 32, bottom: 0, leading: 0, trailing: 0),
            auxiliaryTopLeftWidth: nil,
            auxiliaryTopRightWidth: nil,
            backingScale: 2
        )
        XCTAssertEqual(fallbackNoAux.top, 32, accuracy: 0.001)
        XCTAssertEqual(fallbackNoAux.topExclusionWidth, 0, accuracy: 0.001)

        let portrait = DisplaySafeArea.from(
            frameWidth: 1_080,
            frameHeight: 1_920,
            safeAreaInsets: (top: -5, bottom: .nan, leading: 0, trailing: 0),
            auxiliaryTopLeftWidth: 600,
            auxiliaryTopRightWidth: 600,
            backingScale: 0
        )
        XCTAssertEqual(portrait.top, 0, accuracy: 0.001)
        XCTAssertEqual(portrait.bottom, 0, accuracy: 0.001)
        XCTAssertEqual(portrait.topExclusionWidth, 0, accuracy: 0.001)
        XCTAssertEqual(portrait.backingScale, 1, accuracy: 0.001)
        XCTAssertTrue(portrait.isPortrait)
    }

    func testLegacySingleMirrorAndSplitMigration() {
        let displays = [builtIn, externalA]

        let single = DisplayConfiguration.migrated(
            from: .single,
            theme: .kineticTypography,
            backgroundMode: .pureBlack,
            displays: displays
        )
        XCTAssertFalse(single.mirrored)
        XCTAssertEqual(single.activeAssignments(for: displays, fallbackTheme: .constellation, fallbackBackground: .ambientMesh).map(\.displayID), ["builtin-uuid"])
        XCTAssertEqual(single.independentAssignments["builtin-uuid"]?.theme, .kineticTypography)
        XCTAssertEqual(single.independentAssignments["builtin-uuid"]?.backgroundMode, .pureBlack)

        let mirrored = DisplayConfiguration.migrated(
            from: .mirrored,
            theme: .styleGlide,
            backgroundMode: .fullBleedArtwork,
            displays: displays
        )
        XCTAssertTrue(mirrored.mirrored)
        XCTAssertEqual(mirrored.mirroredAssignment.theme, .styleGlide)
        XCTAssertEqual(mirrored.mirroredAssignment.backgroundMode, .fullBleedArtwork)
        let activeMirrored = mirrored.activeAssignments(for: displays, fallbackTheme: .constellation, fallbackBackground: .ambientMesh)
        XCTAssertEqual(Set(activeMirrored.map(\.displayID)), Set(["builtin-uuid", "ext-a-uuid"]))
        XCTAssertTrue(activeMirrored.allSatisfy { $0.theme == .styleGlide && $0.backgroundMode == .fullBleedArtwork })

        let split = DisplayConfiguration.migrated(
            from: .split,
            theme: .styleShip,
            backgroundMode: .ambientMesh,
            displays: displays
        )
        XCTAssertFalse(split.mirrored)
        XCTAssertEqual(split.independentAssignments["builtin-uuid"]?.theme, .minimalCanvas)
        XCTAssertEqual(split.independentAssignments["ext-a-uuid"]?.theme, .styleShip)

        let splitSingleFallback = DisplayConfiguration.migrated(
            from: .split,
            theme: .styleShip,
            backgroundMode: .ambientMesh,
            displays: [builtIn]
        )
        XCTAssertEqual(splitSingleFallback.independentAssignments["builtin-uuid"]?.theme, .styleShip)
    }

    func testMirrorAdoptsMainWithoutOverwritingIndependentAssignmentsAndReconnectRetains() {
        var config = DisplayConfiguration.migrated(
            from: .split,
            theme: .styleShip,
            backgroundMode: .ambientMesh,
            displays: [builtIn, externalA]
        )
        config.setEnabled(true, for: "builtin-uuid", defaultTheme: .minimalCanvas, defaultBackground: .pureBlack)
        config.updateAssignment(displayID: "builtin-uuid", theme: .kineticTypography, backgroundMode: .fullBleedArtwork)
        config.updateAssignment(displayID: "ext-a-uuid", theme: .styleFisheye, backgroundMode: .fluidArtworkMask)

        // Enabling mirror adopts main display's assignment
        config.setMirrored(true, mainDisplayID: "builtin-uuid")
        XCTAssertTrue(config.mirrored)
        XCTAssertEqual(config.mirroredAssignment.theme, .kineticTypography)
        XCTAssertEqual(config.mirroredAssignment.backgroundMode, .fullBleedArtwork)

        // Editing while mirrored updates shared assignment without overwriting independent assignments
        config.updateAssignment(displayID: "ext-a-uuid", theme: .styleWarp, backgroundMode: .pureBlack)
        XCTAssertEqual(config.mirroredAssignment.theme, .styleWarp)
        XCTAssertEqual(config.independentAssignments["ext-a-uuid"]?.theme, .styleFisheye)
        XCTAssertEqual(config.independentAssignments["ext-a-uuid"]?.backgroundMode, .fluidArtworkMask)

        // Disabling mirror restores original independent assignments
        config.setMirrored(false, mainDisplayID: "builtin-uuid")
        XCTAssertEqual(config.independentAssignments["builtin-uuid"]?.theme, .kineticTypography)
        XCTAssertEqual(config.independentAssignments["ext-a-uuid"]?.theme, .styleFisheye)

        // Disconnecting ext-a hides it from active list while preserving its saved assignment
        let onlyBuiltIn = config.activeAssignments(for: [builtIn], fallbackTheme: .constellation, fallbackBackground: .ambientMesh)
        XCTAssertEqual(onlyBuiltIn.map(\.displayID), ["builtin-uuid"])
        XCTAssertEqual(config.independentAssignments["ext-a-uuid"]?.theme, .styleFisheye)

        // Reconnecting ext-a restores it with its saved assignment
        let reconnected = config.activeAssignments(for: [builtIn, externalA], fallbackTheme: .constellation, fallbackBackground: .ambientMesh)
        XCTAssertEqual(reconnected.first { $0.displayID == "ext-a-uuid" }?.theme, .styleFisheye)
    }

    func testEdgeGlowSpeedClampsAndDecodesLegacyPayload() throws {
        XCTAssertEqual(EdgeGlowConfig(speed: 0.01).speed, 0.2, accuracy: 0.0001)
        XCTAssertEqual(EdgeGlowConfig(speed: 10).speed, 3.0, accuracy: 0.0001)
        XCTAssertEqual(EdgeGlowConfig(speed: .nan).speed, 1.0, accuracy: 0.0001)

        let data = try JSONEncoder().encode(EdgeGlowConfig())
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "speed")
        let legacyData = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(EdgeGlowConfig.self, from: legacyData)
        XCTAssertEqual(decoded.speed, 1.0, accuracy: 0.0001)
    }

    func testAppSettingsUnknownEnumValuesFallBackSafely() throws {
        let data = try JSONEncoder().encode(AppSettings())
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["selectedTheme"] = "futureUnknownTheme"
        object["displayMode"] = "futureUnknownMode"
        object["backdropMode"] = "futureUnknownBackdrop"
        object["backgroundMode"] = "futureUnknownBackground"
        let futureData = try JSONSerialization.data(withJSONObject: object)

        let decoded = try JSONDecoder().decode(AppSettings.self, from: futureData)
        XCTAssertEqual(decoded.selectedTheme, .constellation)
        XCTAssertEqual(decoded.displayMode, .single)
        XCTAssertEqual(decoded.backdropMode, .ambientCanvas)
        XCTAssertEqual(decoded.backgroundMode, .ambientMesh)
    }
}
