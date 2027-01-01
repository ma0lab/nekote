import CoreGraphics
import Testing
@testable import Nekote

private let down: UInt16 = 125

@Test(arguments: [(true, false), (true, true), (false, false)])
func 置き換えたイベントは本物の矢印キーと同じ形になる(isDown: Bool, isRepeat: Bool) throws {
    let event = try #require(MenuKeys.arrowEvent(down, isDown: isDown, isRepeat: isRepeat))
    #expect(event.type == (isDown ? .keyDown : .keyUp))
    #expect(event.keyCode == down)
    #expect(event.isRepeat == isRepeat)
    #expect(event.flags == [.maskNumericPad, .maskSecondaryFn])
}

@Test func ショートカットの修飾キーにShiftは含めない() {
    for flags in [CGEventFlags.maskCommand, .maskControl, .maskAlternate] {
        #expect(flags.hasShortcutModifier)
    }
    #expect(!CGEventFlags.maskShift.hasShortcutModifier)
    #expect(!CGEventFlags.maskAlphaShift.hasShortcutModifier)
}
