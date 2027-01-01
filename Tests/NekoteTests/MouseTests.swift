import CoreGraphics
import Testing
@testable import Nekote

@Test func 左クリックは左ボタンを押して離す() {
    #expect(Mouse.events(for: .left) == [.mouseMoved, .leftMouseDown, .leftMouseUp])
}

@Test func 右クリックは右ボタンを押して離す() {
    #expect(Mouse.events(for: .right) == [.mouseMoved, .rightMouseDown, .rightMouseUp])
}

@Test func 右と下へのスクロールはホイールの負の向きになる() throws {
    let event = try #require(Mouse.scrollEvent(x: 3, y: 20))
    #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == -20)
    #expect(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2) == -3)
    #expect(event.flags.isDisjoint(with: .maskShift))
}

@Test func 自分が送ったクリックを見分ける() throws {
    let own = try #require(Mouse.event(.leftMouseDown, at: .zero, button: .left))
    #expect(Mouse.isOwn(own))
    let other = try #require(CGEvent(
        mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: .zero, mouseButton: .left))
    #expect(!Mouse.isOwn(other))
    #expect(!Mouse.isOwn(nil))
}
