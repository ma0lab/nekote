import CoreGraphics

enum Mouse {
    /// 自分が送ったイベントの印
    private static let mark: Int64 = 0x4E656B6F7465

    static func events(for button: CGMouseButton) -> [CGEventType] {
        [.mouseMoved] + (button == .right ? [.rightMouseDown, .rightMouseUp] : [.leftMouseDown, .leftMouseUp])
    }

    /// count は、続けて押した回数。2なら、直前のクリックと合わせてダブルクリックになる。
    static func click(at point: CGPoint, button: CGMouseButton, count: Int64 = 1, flags: CGEventFlags = []) {
        for type in events(for: button) { post(type, at: point, button: button, count: count, flags: flags) }
    }

    /// 自分が送ったクリックか。ラベルを出している間に届いても、ユーザーの操作とは数えない。
    static func isOwn(_ event: CGEvent?) -> Bool { event?.getIntegerValueField(.eventSourceUserData) == mark }

    static func move(to point: CGPoint) { post(.mouseMoved, at: point, button: .left) }

    private static func post(
        _ type: CGEventType, at point: CGPoint, button: CGMouseButton, count: Int64 = 1, flags: CGEventFlags = []
    ) {
        event(type, at: point, button: button, count: count, flags: flags)?.post(tap: .cghidEventTap)
    }

    static func event(
        _ type: CGEventType, at point: CGPoint, button: CGMouseButton, count: Int64 = 1, flags: CGEventFlags = []
    ) -> CGEvent? {
        let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button)
        event?.flags = flags
        if type != .mouseMoved { event?.setIntegerValueField(.mouseEventClickState, value: count) }
        event?.setIntegerValueField(.eventSourceUserData, value: mark)
        return event
    }

    /// ポインタの下にある所を、右と下を正として動かす。
    static func scroll(x: Int, y: Int) { scrollEvent(x: x, y: y)?.post(tap: .cghidEventTap) }

    static func scrollEvent(x: Int, y: Int) -> CGEvent? {
        let event = CGEvent(
            scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: Int32(-y), wheel2: Int32(-x), wheel3: 0)
        // Shift が付いたままだと、縦の動きが横になる
        event?.flags = []
        return event
    }
}
