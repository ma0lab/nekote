import CoreGraphics

enum Mouse {
    static func events(for button: CGMouseButton) -> [CGEventType] {
        [.mouseMoved] + (button == .right ? [.rightMouseDown, .rightMouseUp] : [.leftMouseDown, .leftMouseUp])
    }

    static func click(at point: CGPoint, button: CGMouseButton) {
        for type in events(for: button) { post(type, at: point, button: button) }
    }

    static func move(to point: CGPoint) { post(.mouseMoved, at: point, button: .left) }

    private static func post(_ type: CGEventType, at point: CGPoint, button: CGMouseButton) {
        let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button)
        event?.flags = []
        if type != .mouseMoved { event?.setIntegerValueField(.mouseEventClickState, value: 1) }
        event?.post(tap: .cghidEventTap)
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
