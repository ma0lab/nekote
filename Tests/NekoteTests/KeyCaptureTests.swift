import CoreGraphics
import NekoteCore
import Testing
@testable import Nekote

private let f: UInt16 = 3

@Test func Shiftと一緒に打った文字を見分ける() {
    #expect(KeyCapture.Key(keyCode: f, flags: []) == .character("F", nil))
    #expect(KeyCapture.Key(keyCode: f, flags: .maskShift) == .character("F", .shift))
    #expect(KeyCapture.Key(keyCode: f, flags: .maskAlphaShift) == .character("F", nil), "Caps Lock は数えない")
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
        #expect(KeyCapture.Key(keyCode: Keys.up, flags: flags) == .up)
        #expect(KeyCapture.Key(keyCode: Keys.down, flags: flags) == .down)
    }
}

@Test func ラベルに使う文字だけはCommandと一緒に打っても受け取る() {
    let w: UInt16 = 13
    func key(_ keyCode: UInt16, _ flags: CGEventFlags) -> KeyCapture.Key {
        KeyCapture.Key(keyCode: keyCode, flags: flags, commandKeys: [f])
    }
    #expect(key(f, .maskCommand) == .character("F", .command))
    #expect(key(f, [.maskCommand, .maskAlphaShift]) == .character("F", .command), "Caps Lock は数えない")
    #expect(key(w, .maskCommand) == .shortcut(keyCode: w))
    for other in [CGEventFlags.maskShift, .maskControl, .maskAlternate] {
        #expect(key(f, [.maskCommand, other]) == .shortcut(keyCode: f))
    }
}

@Test(arguments: [[], [f]] as [Set<UInt16>])
func DeleteはCommandだけと一緒ならラベルの文字を消す(commandKeys: Set<UInt16>) {
    func key(_ flags: CGEventFlags) -> KeyCapture.Key {
        KeyCapture.Key(keyCode: Keys.delete, flags: flags, commandKeys: commandKeys)
    }
    #expect(key(.maskCommand) == .delete)
    for flags in [[.maskCommand, .maskShift], [.maskCommand, .maskAlternate], .maskControl] as [CGEventFlags] {
        #expect(key(flags) == .shortcut(keyCode: Keys.delete))
    }
}

@Test func returnは頼まれたときだけCommandと一緒でも受け取る() {
    for code in Keys.returns {
        #expect(KeyCapture.Key(keyCode: code, flags: []) == .enter(nil))
        #expect(KeyCapture.Key(keyCode: code, flags: .maskShift) == .enter(.shift))
        #expect(KeyCapture.Key(keyCode: code, flags: .maskCommand) == .shortcut(keyCode: code))
        #expect(KeyCapture.Key(keyCode: code, flags: .maskCommand, commandKeys: Keys.returns) == .enter(.command))
        #expect(KeyCapture.Key(keyCode: code, flags: .maskAlternate, commandKeys: Keys.returns) == .shortcut(keyCode: code))
    }
}

@Test(arguments: [44, 75] as [UInt16])
func テンキーのスラッシュも同じ文字とみなす(keyCode: UInt16) {
    #expect(KeyCapture.Key(keyCode: keyCode, flags: []) == .character("/", nil))
}

@Test func 上下の矢印は頼まれたときだけCommandと一緒でも受け取る() {
    for (code, key) in [(Keys.up, .up), (Keys.down, .down)] as [(UInt16, KeyCapture.Key)] {
        #expect(KeyCapture.Key(keyCode: code, flags: .maskCommand) == .shortcut(keyCode: code))
        #expect(KeyCapture.Key(keyCode: code, flags: .maskCommand, commandKeys: [code]) == key)
        #expect(KeyCapture.Key(keyCode: code, flags: [.maskCommand, .maskShift], commandKeys: [code]) == .shortcut(keyCode: code))
    }
}

@Test func Commandと一緒に打ったキーだけは2回目を受け取るキーコードが分かる() {
    let one: UInt16 = 18
    for (code, expected) in [(one, Set([one])), (f, Set([f])), (36, Keys.returns), (76, Keys.returns)] {
        #expect(KeyCapture.Key(keyCode: code, flags: .maskCommand, commandKeys: [code]).commandKeyCodes == expected)
        #expect(KeyCapture.Key(keyCode: code, flags: []).commandKeyCodes.isEmpty)
        #expect(KeyCapture.Key(keyCode: code, flags: .maskShift).commandKeyCodes.isEmpty)
    }
}
