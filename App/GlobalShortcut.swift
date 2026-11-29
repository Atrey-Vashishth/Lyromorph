import Carbon
import Foundation
import LyromorphCore

@MainActor
final class GlobalShortcutController {
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var action: () -> Void = {}

    func update(shortcut: GlobalShortcut?, action: @escaping () -> Void) {
        unregister()
        self.action = action
        guard let shortcut else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let shortcut = Unmanaged<GlobalShortcutController>.fromOpaque(userData).takeUnretainedValue()
                Task { @MainActor in shortcut.action() }
                return noErr
            },
            1,
            &eventType,
            userData,
            &handler
        )
        let identifier = EventHotKeyID(signature: OSType(0x4C554D4E), id: 1)
        RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            identifier,
            GetApplicationEventTarget(),
            0,
            &hotKey
        )
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
        hotKey = nil
        handler = nil
    }
}
