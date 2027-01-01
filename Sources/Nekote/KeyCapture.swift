import AppKit
import NekoteCore

/// ラベルを出している間だけ、キー入力を横取りする。日本語入力より手前で受け取る。
final class KeyCapture {
    enum Key: Equatable {
        case character(Character, isShifted: Bool)
        case delete, escape, other
        /// ⌘ などと一緒に押されたキー。横取りせず、そのまま通す。
        case shortcut(keyCode: UInt16)

        init(keyCode: UInt16, flags: CGEventFlags) {
            if !flags.isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate]) {
                self = .shortcut(keyCode: keyCode)
            } else if keyCode == Keys.escape {
                self = .escape
            } else if keyCode == Keys.delete {
                self = .delete
            } else if let character = Keys.character(for: keyCode) {
                self = .character(character, isShifted: flags.contains(.maskShift))
            } else {
                self = .other
            }
        }
    }

    private let onKey: (Key) -> Void
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var swallowed: Set<UInt16> = []

    init?(onKey: @escaping (Key) -> Void) {
        self.onKey = onKey
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue)
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, context in
                Unmanaged<KeyCapture>.fromOpaque(context!).takeUnretainedValue().handle(type, event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return nil }
        source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFMachPortInvalidate(tap)
        self.tap = nil
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        }
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        if type == .keyUp { return swallowed.remove(keyCode) == nil ? pass : nil }

        let key = Key(keyCode: keyCode, flags: event.flags)
        if case .shortcut = key {
            emit(key)
            return pass
        }
        swallowed.insert(keyCode)
        if event.getIntegerValueField(.keyboardEventAutorepeat) != 0, key != .delete { return nil }
        emit(key)
        return nil
    }

    /// 処理の中で自分が止められることがあるので、イベントを返し終えてから伝える。
    private func emit(_ key: Key) {
        DispatchQueue.main.async { [onKey] in onKey(key) }
    }
}
