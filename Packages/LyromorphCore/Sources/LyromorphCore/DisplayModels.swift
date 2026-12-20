import Foundation

public struct DisplaySafeArea: Codable, Hashable, Sendable {
    public var top: Double
    public var bottom: Double
    public var leading: Double
    public var trailing: Double
    public var topExclusionWidth: Double
    public var backingScale: Double
    public var isPortrait: Bool

    public static let zero = DisplaySafeArea(
        top: 0,
        bottom: 0,
        leading: 0,
        trailing: 0,
        topExclusionWidth: 0,
        backingScale: 1,
        isPortrait: false
    )

    public init(
        top: Double = 0,
        bottom: Double = 0,
        leading: Double = 0,
        trailing: Double = 0,
        topExclusionWidth: Double = 0,
        backingScale: Double = 1,
        isPortrait: Bool = false
    ) {
        self.top = Self.clampNonNegative(top)
        self.bottom = Self.clampNonNegative(bottom)
        self.leading = Self.clampNonNegative(leading)
        self.trailing = Self.clampNonNegative(trailing)
        self.topExclusionWidth = Self.clampNonNegative(topExclusionWidth)
        self.backingScale = backingScale.isFinite ? max(1, backingScale) : 1
        self.isPortrait = isPortrait
    }

    public static func from(
        frameWidth: Double,
        frameHeight: Double,
        safeAreaInsets: (top: Double, bottom: Double, leading: Double, trailing: Double),
        auxiliaryTopLeftWidth: Double?,
        auxiliaryTopRightWidth: Double?,
        backingScale: Double
    ) -> DisplaySafeArea {
        let safeWidth = frameWidth.isFinite ? max(0, frameWidth) : 0
        let safeHeight = frameHeight.isFinite ? max(0, frameHeight) : 0
        let topInset = clampNonNegative(safeAreaInsets.top)
        let exclusionWidth: Double
        if topInset > 0,
           let leftW = auxiliaryTopLeftWidth, leftW.isFinite, leftW > 0,
           let rightW = auxiliaryTopRightWidth, rightW.isFinite, rightW > 0,
           leftW + rightW < safeWidth {
            exclusionWidth = max(0, safeWidth - leftW - rightW)
        } else {
            exclusionWidth = 0
        }
        return DisplaySafeArea(
            top: topInset,
            bottom: safeAreaInsets.bottom,
            leading: safeAreaInsets.leading,
            trailing: safeAreaInsets.trailing,
            topExclusionWidth: exclusionWidth,
            backingScale: backingScale,
            isPortrait: safeHeight > safeWidth
        )
    }

    private static func clampNonNegative(_ value: Double) -> Double {
        value.isFinite ? max(0, value) : 0
    }
}

public struct DisplayDescriptor: Equatable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var isMain: Bool
    public var isBuiltIn: Bool
    public var frameWidth: Double
    public var frameHeight: Double
    public var safeArea: DisplaySafeArea

    public init(
        id: String,
        name: String,
        isMain: Bool,
        isBuiltIn: Bool,
        frameWidth: Double,
        frameHeight: Double,
        safeArea: DisplaySafeArea = .zero
    ) {
        self.id = id
        self.name = name
        self.isMain = isMain
        self.isBuiltIn = isBuiltIn
        self.frameWidth = frameWidth.isFinite ? max(0, frameWidth) : 0
        self.frameHeight = frameHeight.isFinite ? max(0, frameHeight) : 0
        self.safeArea = safeArea
    }
}

public struct DisplayAssignment: Codable, Hashable, Sendable {
    public var displayID: String
    public var isEnabled: Bool
    public var theme: VisualizerThemeKind
    public var backgroundMode: BackgroundMode

    public init(
        displayID: String,
        isEnabled: Bool = true,
        theme: VisualizerThemeKind = .constellation,
        backgroundMode: BackgroundMode = .ambientMesh
    ) {
        self.displayID = displayID
        self.isEnabled = isEnabled
        self.theme = theme
        self.backgroundMode = backgroundMode
    }
}

public struct DisplayRenderContext: Equatable, Hashable, Sendable {
    public var displayID: String
    public var label: String
    public var assignment: DisplayAssignment
    public var safeArea: DisplaySafeArea

    public init(
        displayID: String,
        label: String,
        assignment: DisplayAssignment,
        safeArea: DisplaySafeArea
    ) {
        self.displayID = displayID
        self.label = label
        self.assignment = assignment
        self.safeArea = safeArea
    }
}

public enum DisplayLabeler {
    public static func labels(for displays: [DisplayDescriptor]) -> [String: String] {
        var counts: [String: Int] = [:]
        for display in displays {
            counts[display.name, default: 0] += 1
        }
        var seen: [String: Int] = [:]
        var result: [String: String] = [:]
        for display in displays {
            if (counts[display.name] ?? 0) > 1 {
                let index = (seen[display.name] ?? 0) + 1
                seen[display.name] = index
                result[display.id] = "\(display.name) (\(index))"
            } else {
                result[display.id] = display.name
            }
        }
        return result
    }
}

public struct DisplayConfiguration: Codable, Hashable, Sendable {
    public var mirrored: Bool
    public var mirroredAssignment: DisplayAssignment
    public var independentAssignments: [String: DisplayAssignment]

    public init(
        mirrored: Bool = false,
        mirroredAssignment: DisplayAssignment = DisplayAssignment(displayID: "mirrored"),
        independentAssignments: [String: DisplayAssignment] = [:]
    ) {
        self.mirrored = mirrored
        self.mirroredAssignment = mirroredAssignment
        self.independentAssignments = independentAssignments
    }

    public static func migrated(
        from legacyMode: DisplayMode,
        theme: VisualizerThemeKind,
        backgroundMode: BackgroundMode,
        displays: [DisplayDescriptor]
    ) -> DisplayConfiguration {
        var independent: [String: DisplayAssignment] = [:]
        let mirroredAssignment = DisplayAssignment(
            displayID: "mirrored",
            isEnabled: true,
            theme: theme,
            backgroundMode: backgroundMode
        )

        guard !displays.isEmpty else {
            return DisplayConfiguration(
                mirrored: legacyMode == .mirrored,
                mirroredAssignment: mirroredAssignment,
                independentAssignments: independent
            )
        }

        switch legacyMode {
        case .single:
            let primaryID = displays.first(where: \.isMain)?.id ?? displays[0].id
            for display in displays {
                independent[display.id] = DisplayAssignment(
                    displayID: display.id,
                    isEnabled: display.id == primaryID,
                    theme: theme,
                    backgroundMode: backgroundMode
                )
            }
            return DisplayConfiguration(
                mirrored: false,
                mirroredAssignment: mirroredAssignment,
                independentAssignments: independent
            )

        case .mirrored:
            for display in displays {
                independent[display.id] = DisplayAssignment(
                    displayID: display.id,
                    isEnabled: true,
                    theme: theme,
                    backgroundMode: backgroundMode
                )
            }
            return DisplayConfiguration(
                mirrored: true,
                mirroredAssignment: mirroredAssignment,
                independentAssignments: independent
            )

        case .split:
            let builtIn = displays.first(where: \.isBuiltIn)
            let external = displays.first(where: { !$0.isBuiltIn })
            if let builtIn, let external {
                for display in displays {
                    let isEnabled = display.id == builtIn.id || display.id == external.id
                    let assignedTheme = display.id == builtIn.id ? VisualizerThemeKind.minimalCanvas : theme
                    independent[display.id] = DisplayAssignment(
                        displayID: display.id,
                        isEnabled: isEnabled,
                        theme: assignedTheme,
                        backgroundMode: backgroundMode
                    )
                }
            } else {
                let primaryID = displays.first(where: \.isMain)?.id ?? displays[0].id
                for display in displays {
                    independent[display.id] = DisplayAssignment(
                        displayID: display.id,
                        isEnabled: display.id == primaryID,
                        theme: theme,
                        backgroundMode: backgroundMode
                    )
                }
            }
            return DisplayConfiguration(
                mirrored: false,
                mirroredAssignment: mirroredAssignment,
                independentAssignments: independent
            )
        }
    }

    public mutating func setMirrored(_ enabled: Bool, mainDisplayID: String?) {
        if enabled && !mirrored {
            if let mainDisplayID, let mainAssignment = independentAssignments[mainDisplayID] {
                mirroredAssignment = DisplayAssignment(
                    displayID: "mirrored",
                    isEnabled: true,
                    theme: mainAssignment.theme,
                    backgroundMode: mainAssignment.backgroundMode
                )
            }
        }
        mirrored = enabled
    }

    public mutating func setEnabled(
        _ enabled: Bool,
        for displayID: String,
        defaultTheme: VisualizerThemeKind,
        defaultBackground: BackgroundMode
    ) {
        if var existing = independentAssignments[displayID] {
            existing.isEnabled = enabled
            independentAssignments[displayID] = existing
        } else {
            independentAssignments[displayID] = DisplayAssignment(
                displayID: displayID,
                isEnabled: enabled,
                theme: defaultTheme,
                backgroundMode: defaultBackground
            )
        }
    }

    public mutating func updateAssignment(
        displayID: String?,
        theme: VisualizerThemeKind? = nil,
        backgroundMode: BackgroundMode? = nil
    ) {
        if mirrored {
            if let theme { mirroredAssignment.theme = theme }
            if let backgroundMode { mirroredAssignment.backgroundMode = backgroundMode }
            return
        }
        guard let displayID else { return }
        var assignment = independentAssignments[displayID] ?? DisplayAssignment(displayID: displayID)
        if let theme { assignment.theme = theme }
        if let backgroundMode { assignment.backgroundMode = backgroundMode }
        independentAssignments[displayID] = assignment
    }

    public func isEnabled(for displayID: String, defaultEnabled: Bool = false) -> Bool {
        independentAssignments[displayID]?.isEnabled ?? defaultEnabled
    }

    public func activeAssignments(
        for connectedDisplays: [DisplayDescriptor],
        fallbackTheme: VisualizerThemeKind,
        fallbackBackground: BackgroundMode
    ) -> [DisplayAssignment] {
        connectedDisplays.compactMap { display in
            let saved = independentAssignments[display.id]
            let isEnabled = saved?.isEnabled ?? (mirrored ? true : display.isMain)
            guard isEnabled else { return nil }
            if mirrored {
                return DisplayAssignment(
                    displayID: display.id,
                    isEnabled: true,
                    theme: mirroredAssignment.theme,
                    backgroundMode: mirroredAssignment.backgroundMode
                )
            }
            if let saved {
                return saved
            }
            return DisplayAssignment(
                displayID: display.id,
                isEnabled: true,
                theme: fallbackTheme,
                backgroundMode: fallbackBackground
            )
        }
    }
}
