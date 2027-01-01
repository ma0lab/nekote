import CoreGraphics

enum Mouse {
    static func events(for button: CGMouseButton) -> [CGEventType] {
        [.mouseMoved] + (button == .right ? [.rightMouseDown, .rightMouseUp] : [.leftMouseDown, .leftMouseUp])
    }

    static func click(at point: CGPoint, button: CGMouseButton) {
        for type in events(for: button) {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button)
            event?.flags = []
            if type != .mouseMoved { event?.setIntegerValueField(.mouseEventClickState, value: 1) }
            event?.post(tap: .cghidEventTap)
        }
    }
}
