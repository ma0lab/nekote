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

@Test func 二回目のクリックはダブルクリックとして届く() throws {
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
        let first = try #require(Mouse.event(type, at: .zero, button: .left))
        #expect(first.getIntegerValueField(.mouseEventClickState) == 1)
        let second = try #require(Mouse.event(type, at: .zero, button: .left, count: 2))
        #expect(second.getIntegerValueField(.mouseEventClickState) == 2)
    }
}

@Test func 修飾キーは頼んだときだけクリックに付く() throws {
    for type in Mouse.events(for: .left) {
        #expect(try #require(Mouse.event(type, at: .zero, button: .left)).flags.isEmpty)
        #expect(try #require(Mouse.event(type, at: .zero, button: .left, flags: .maskCommand)).flags == .maskCommand)
    }
}
