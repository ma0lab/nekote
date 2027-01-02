import AppKit
import Testing
@testable import Nekote

private let down: UInt16 = 125
private let f: UInt16 = 3
private let j: UInt16 = 38
private let returnKey: UInt16 = 36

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

@MainActor @Test func ラベルの最後の文字をもう一度打つと一度だけ知らせる() {
    let keys = MenuKeys(pid: getpid())
    var count = 0
    #expect(!keys.takeSecondPress(.character("J", nil), at: 10), "クリックの前")

    keys.waitForSecondPress(of: .character("J", nil), at: 10) { count += 1 }
    #expect(keys.takeSecondPress(.character("J", nil), at: 10.1))
    #expect(!keys.takeSecondPress(.character("J", nil), at: 10.1))
    #expect(count == 1)
}

@MainActor @Test(arguments: [.character("F", nil), .character("J", .shift), .character("J", .command), .escape, .shortcut(keyCode: j)]
    as [KeyCapture.Key])
func 間に別のキーを打ったら二回目とみなさない(key: KeyCapture.Key) {
    let keys = MenuKeys(pid: getpid())
    var count = 0
    keys.waitForSecondPress(of: .character("J", nil), at: 10) { count += 1 }
    #expect(!keys.takeSecondPress(key, at: 10.1))
    #expect(!keys.takeSecondPress(.character("J", nil), at: 10.1))
    #expect(count == 0)
}

@MainActor @Test func 終わったあとは二回目を待たない() {
    let keys = MenuKeys(pid: getpid())
    var count = 0
    keys.waitForSecondPress(of: .character("J", nil), at: 10) { count += 1 }
    keys.stop("テスト")
    #expect(!keys.takeSecondPress(.character("J", nil), at: 10.1))
    #expect(count == 0)
}

@MainActor @Test func 間隔を過ぎたら二回目とみなさない() {
    let keys = MenuKeys(pid: getpid())
    var count = 0
    keys.waitForSecondPress(of: .character("J", nil), at: 10) { count += 1 }
    #expect(!keys.takeSecondPress(.character("J", nil), at: 10 + NSEvent.doubleClickInterval + 0.1))
    #expect(count == 0)
}

@MainActor @Test func 長押しの繰り返しは二回目と数えない() throws {
    let keys = MenuKeys(pid: getpid())
    var count = 0
    keys.waitForSecondPress(of: .character("J", nil), at: ProcessInfo.processInfo.systemUptime) { count += 1 }

    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: true))
    event.flags = []
    event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
    _ = keys.handle(.keyDown, event)
    #expect(count == 0)

    event.setIntegerValueField(.keyboardEventAutorepeat, value: 0)
    #expect(keys.handle(.keyDown, event) == nil, "アプリには届けない")
    _ = keys.handle(.keyDown, event)
    #expect(count == 1)
}

@MainActor @Test func Commandを押したままの繰り返しはアプリに届けない() throws {
    let keys = MenuKeys(pid: getpid())
    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: true))
    event.flags = .maskCommand
    event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
    #expect(keys.handle(.keyDown, event) == nil)
}

@MainActor @Test func 名前で探して押したあとはもう一度のreturnが二回目になる() {
    let keys = MenuKeys(pid: getpid())
    var count = 0
    keys.waitForSecondPress(of: .enter(nil), at: 10) { count += 1 }
    #expect(keys.takeSecondPress(.enter(nil), at: 10.1))
    #expect(count == 1)
}

@MainActor @Test func 二回目に使ったキーは離したこともアプリに届けない() throws {
    let keys = MenuKeys(pid: getpid())
    keys.waitForSecondPress(of: .character("J", nil), at: ProcessInfo.processInfo.systemUptime) {}
    let press = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: true))
    let release = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: false))
    press.flags = []
    #expect(keys.handle(.keyDown, press) == nil)
    #expect(keys.handle(.keyUp, release) == nil)
    #expect(keys.handle(.keyDown, press) != nil)
    #expect(keys.handle(.keyUp, release) != nil)
}

@MainActor @Test func Dockで押したあとはアプリが切り替わっても二回目を捨てる() throws {
    let keys = MenuKeys(pid: getpid())
    keys.waitForSecondPress(
        of: .character("J", nil), at: ProcessInfo.processInfo.systemUptime, survivesSwitch: true) {}
    keys.appSwitched()
    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: true))
    event.flags = []
    #expect(keys.handle(.keyDown, event) == nil)
    #expect(keys.handle(.keyDown, event) != nil, "捨てるのは一度だけ")
}

@MainActor @Test func Dockで押して切り替わったあとも別のキーは届き二回目を待つのをやめる() throws {
    let keys = waitingAfterSwitch()
    let other = try #require(CGEvent(keyboardEventSource: nil, virtualKey: f, keyDown: true))
    let same = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: true))
    other.flags = []
    same.flags = []
    #expect(keys.handle(.keyDown, other) != nil)
    #expect(keys.handle(.keyDown, same) != nil)
}

@MainActor @Test func Dockで押して切り替わったあとの長押しの繰り返しは二回目と数えずに捨てる() throws {
    let keys = waitingAfterSwitch()
    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: true))
    event.flags = []
    event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
    #expect(keys.handle(.keyDown, event) == nil)
    event.setIntegerValueField(.keyboardEventAutorepeat, value: 0)
    #expect(keys.handle(.keyDown, event) == nil, "二回目")
    #expect(keys.handle(.keyDown, event) != nil, "捨てるのは一度だけ")
}

@MainActor @Test func Dockで押して切り替わったあとにCommandと一緒に打ったキーは届く() throws {
    let keys = waitingAfterSwitch()
    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: true))
    event.flags = .maskCommand
    #expect(keys.handle(.keyDown, event) != nil)
}

/// Dock で J を押し、アプリが切り替わったところ
@MainActor private func waitingAfterSwitch() -> MenuKeys {
    let keys = MenuKeys(pid: getpid())
    keys.waitForSecondPress(
        of: .character("J", nil), at: ProcessInfo.processInfo.systemUptime, survivesSwitch: true) {}
    keys.appSwitched()
    return keys
}

@MainActor @Test func アプリが切り替わったら二回目を待たない() {
    let keys = MenuKeys(pid: getpid())
    keys.waitForSecondPress(of: .character("J", nil), at: 10) {}
    keys.appSwitched()
    #expect(!keys.takeSecondPress(.character("J", nil), at: 10.1))
}

@MainActor @Test func Dockで押したあとも起動キーを押したら二回目を待たない() {
    let keys = MenuKeys(pid: getpid())
    keys.waitForSecondPress(of: .character("J", nil), at: 10, survivesSwitch: true) {}
    keys.stop("起動キー")
    #expect(!keys.takeSecondPress(.character("J", nil), at: 10.1))
}

@MainActor @Test(arguments: [(j, .character("J", .command)), (returnKey, .enter(.command))] as [(UInt16, KeyCapture.Key)])
func Commandと一緒に二回打っても二回目を捨てる(keyCode: UInt16, key: KeyCapture.Key) throws {
    let keys = MenuKeys(pid: getpid())
    keys.waitForSecondPress(of: key, at: ProcessInfo.processInfo.systemUptime) {}
    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true))
    event.flags = .maskCommand
    #expect(keys.handle(.keyDown, event) == nil)
}

@MainActor @Test func 文字のあとにCommandと一緒に打ったキーはアプリに届ける() throws {
    let keys = MenuKeys(pid: getpid())
    var count = 0
    keys.waitForSecondPress(of: .character("J", nil), at: ProcessInfo.processInfo.systemUptime) { count += 1 }
    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: j, keyDown: true))
    event.flags = .maskCommand
    #expect(keys.handle(.keyDown, event) != nil)
    #expect(count == 0)
}

@MainActor @Test(arguments: [49, 48, 53, 126, 125, 122] as [UInt16])
func 二回目を待つ間もCommandと一緒に打った文字以外のキーはアプリに届ける(keyCode: UInt16) throws {
    let keys = MenuKeys(pid: getpid())
    var count = 0
    keys.waitForSecondPress(of: .enter(.command), at: ProcessInfo.processInfo.systemUptime) { count += 1 }
    let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true))
    event.flags = .maskCommand
    #expect(keys.handle(.keyDown, event) === event)
    #expect(!keys.takeSecondPress(.enter(.command), at: ProcessInfo.processInfo.systemUptime), "待つのをやめる")
    #expect(count == 0)
}
