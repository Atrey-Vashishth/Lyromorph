import Foundation
import IOKit.ps

struct PowerState: Equatable, Sendable {
    var isOnBattery: Bool
    var isLowPowerMode: Bool

    var label: String {
        if isLowPowerMode { return "Low Power" }
        if isOnBattery { return "Battery" }
        return "AC"
    }
}

final class PowerStateMonitor: Sendable {
    private let provider: @Sendable () -> PowerState

    init(provider: @escaping @Sendable () -> PowerState = PowerStateMonitor.systemPowerState) {
        self.provider = provider
    }

    func currentState() -> PowerState {
        provider()
    }

    static func systemPowerState() -> PowerState {
        let isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        var isOnBattery = false
        if let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let type = IOPSGetProvidingPowerSourceType(blob)?.takeUnretainedValue() as String? {
            isOnBattery = (type == kIOPSBatteryPowerValue)
        }
        return PowerState(isOnBattery: isOnBattery, isLowPowerMode: isLowPower)
    }
}
