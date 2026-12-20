import Foundation
import IOKit.pwr_mgt
import LyromorphCore

@MainActor
final class DisplaySleepController {
    private let createAssertion: (String) -> UInt32
    private let releaseAssertion: (UInt32) -> Void
    private var assertionID: UInt32 = 0

    init(
        createAssertion: @escaping (String) -> UInt32 = DisplaySleepController.systemCreateAssertion,
        releaseAssertion: @escaping (UInt32) -> Void = DisplaySleepController.systemReleaseAssertion
    ) {
        self.createAssertion = createAssertion
        self.releaseAssertion = releaseAssertion
    }

    func update(isPlaying: Bool, keepAwake: Bool, screensaverVisible: Bool) {
        let shouldHold = ScreensaverPolicy.shouldHoldDisplaySleep(
            keepAwake: keepAwake,
            isPlaying: isPlaying,
            screensaverVisible: screensaverVisible
        )
        if shouldHold {
            guard assertionID == 0 else { return }
            assertionID = createAssertion("Lyromorph is playing music")
        } else {
            stop()
        }
    }

    func stop() {
        guard assertionID != 0 else { return }
        let id = assertionID
        assertionID = 0
        releaseAssertion(id)
    }

    nonisolated private static func systemCreateAssertion(reason: String) -> UInt32 {
        var assertionID = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &assertionID
        )
        return result == kIOReturnSuccess ? assertionID : 0
    }

    nonisolated private static func systemReleaseAssertion(_ id: UInt32) {
        IOPMAssertionRelease(IOPMAssertionID(id))
    }
}
