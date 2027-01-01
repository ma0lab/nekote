import Testing
@testable import NekoteCore

private let s: UInt16 = 1, d: UInt16 = 2, f: UInt16 = 3

private extension ScrollKeyFilter {
    mutating func press(_ keyCode: UInt16, isRepeat: Bool = false) -> Action {
        press(keyCode, isRepeat: isRepeat, hasModifier: false)
    }
}

/// キーを押したまま、スクロールを終えたところ。
private func stopped(holding keys: UInt16...) -> ScrollKeyFilter {
    var filter = ScrollKeyFilter(swallowed: [])
    for key in keys { _ = filter.press(key) }
    filter.stop()
    return filter
}

@Test func スクロール中のキーは離すまで受け取る() {
    var filter = ScrollKeyFilter(swallowed: [])
    #expect(filter.press(s) == .take(isNew: true))
    #expect(filter.press(s, isRepeat: true) == .take(isNew: false))
    #expect(filter.release(s) == .drop)
    #expect(!filter.isFinished, "終えるまでは、続きがある")
    filter.stop()
    #expect(filter.isFinished)
}

@Test func 終えたあとは押したままのキーを離すまで捨てる() {
    var filter = stopped(holding: s)
    #expect(filter.press(s, isRepeat: true) == .drop)
    #expect(!filter.isFinished)
    #expect(filter.release(s) == .drop)
    #expect(filter.isFinished)
}

@Test(arguments: [s, f])
func 終えたあとに新しく打ったキーは通して残りを忘れる(key: UInt16) {
    var filter = stopped(holding: s, d)
    #expect(filter.press(key) == .pass)
    #expect(filter.isFinished)
    #expect(filter.press(key, isRepeat: true) == .pass)
    #expect(filter.release(key) == .pass)
}

@Test func 始める前から押しているキーは離したことも捨てる() {
    var filter = ScrollKeyFilter(swallowed: [Keys.space])
    #expect(filter.release(Keys.space) == .drop)
    #expect(filter.release(Keys.space) == .pass)
}

@Test(arguments: [[], [s]] as [Set<UInt16>])
func 修飾キーつきは押したことも離したことも通す(swallowed: Set<UInt16>) {
    var filter = ScrollKeyFilter(swallowed: swallowed)
    #expect(filter.press(s, isRepeat: false, hasModifier: true) == .shortcut)
    filter.stop()
    #expect(filter.release(s) == .pass)
}
