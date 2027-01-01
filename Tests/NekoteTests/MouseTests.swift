import CoreGraphics
import Testing
@testable import Nekote

@Test func 左クリックは左ボタンを押して離す() {
    #expect(Mouse.events(for: .left) == [.mouseMoved, .leftMouseDown, .leftMouseUp])
}

@Test func 右クリックは右ボタンを押して離す() {
    #expect(Mouse.events(for: .right) == [.mouseMoved, .rightMouseDown, .rightMouseUp])
}
