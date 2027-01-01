import CoreGraphics

/// キー入力を、どのアプリよりも、日本語入力よりも手前で受け取る。
final class KeyTap {
    /// 返したイベントが、本来の届け先に渡る。nil なら、どこにも届かない。
    private let handler: (CGEventType, CGEvent) -> CGEvent?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    init?(handler: @escaping (CGEventType, CGEvent) -> CGEvent?) {
        self.handler = handler
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue)
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, context in
                Unmanaged<KeyTap>.fromOpaque(context!).takeUnretainedValue().handle(type, event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return nil }
        source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    deinit { stop() }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFMachPortInvalidate(tap)
        self.tap = nil
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        guard let result = handler(type, event) else { return nil }
        // 新しく作ったイベントは、受け取った側が解放する
        return result === event ? Unmanaged.passUnretained(event) : Unmanaged.passRetained(result)
    }
}

extension CGEvent {
    var keyCode: UInt16 { UInt16(getIntegerValueField(.keyboardEventKeycode)) }
    var isRepeat: Bool { getIntegerValueField(.keyboardEventAutorepeat) != 0 }
}

extension CGEventFlags {
    /// ⌘・⌃・⌥ のどれかが押されている。
    var hasShortcutModifier: Bool { !isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate]) }

    /// ⌘ だけが押されている。Caps Lock は数えない。
    var isOnlyCommand: Bool {
        intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift]) == .maskCommand
    }
}
