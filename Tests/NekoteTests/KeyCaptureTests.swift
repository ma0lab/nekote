import CoreGraphics
import NekoteCore
import Testing
@testable import Nekote

private let f: UInt16 = 3

@Test func Shiftと一緒に打った文字を見分ける() {
    #expect(KeyCapture.Key(keyCode: f, flags: []) == .character("F", isShifted: false))
    #expect(KeyCapture.Key(keyCode: f, flags: .maskShift) == .character("F", isShifted: true))
    #expect(KeyCapture.Key(keyCode: f, flags: .maskAlphaShift) == .character("F", isShifted: false), "Caps Lock は数えない")
}

@Test(arguments: [CGEventFlags.maskCommand, .maskControl, .maskAlternate])
func ほかの修飾キーがあればShiftがあっても横取りしない(modifier: CGEventFlags) {
    #expect(KeyCapture.Key(keyCode: f, flags: modifier) == .shortcut(keyCode: f))
    #expect(KeyCapture.Key(keyCode: f, flags: [modifier, .maskShift]) == .shortcut(keyCode: f))
}

@Test func 文字以外のキーはShiftがあっても同じ() {
    for flags in [CGEventFlags(), .maskShift] {
        #expect(KeyCapture.Key(keyCode: Keys.escape, flags: flags) == .escape)
        #expect(KeyCapture.Key(keyCode: Keys.delete, flags: flags) == .delete)
        #expect(KeyCapture.Key(keyCode: Keys.space, flags: flags) == .space)
        #expect(KeyCapture.Key(keyCode: Keys.tab, flags: flags) == .tab)
    }
}
