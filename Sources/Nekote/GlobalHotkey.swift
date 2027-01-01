import Carbon
import NekoteCore

/// どのアプリが前面でも効く起動キー。
final class GlobalHotkey {
    var onPress: () -> Void = {}
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            Unmanaged<GlobalHotkey>.fromOpaque(context!).takeUnretainedValue().onPress()
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }

    func register(_ hotkey: Hotkey) -> Bool {
        unregister()
        var modifiers = 0
        if hotkey.modifiers.contains(.command) { modifiers |= cmdKey }
        if hotkey.modifiers.contains(.shift) { modifiers |= shiftKey }
        if hotkey.modifiers.contains(.option) { modifiers |= optionKey }
        if hotkey.modifiers.contains(.control) { modifiers |= controlKey }
        let id = EventHotKeyID(signature: 0x4E4B_5445, id: 1) // "NKTE"
        return RegisterEventHotKey(
            UInt32(hotkey.keyCode), UInt32(modifiers), id, GetApplicationEventTarget(), 0, &reference) == noErr
    }
}
