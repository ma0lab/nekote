import Testing
@testable import NekoteCore

private let w: UInt16 = 13, a: UInt16 = 0, s: UInt16 = 1, d: UInt16 = 2
private let up: UInt16 = 126, left: UInt16 = 123, down: UInt16 = 125, right: UInt16 = 124
private let f: UInt16 = 3, enter: UInt16 = 36

private func filter(isEnabled: Bool) -> MenuKeyFilter {
    var filter = MenuKeyFilter()
    filter.isEnabled = isEnabled
    return filter
}

private extension MenuKeyFilter {
    mutating func press(_ keyCode: UInt16, isRepeat: Bool = false, at time: Double = 0) -> Action {
        press(keyCode, isRepeat: isRepeat, hasModifier: false, at: time)
    }
}

@Test(arguments: [(w, up), (a, left), (s, down), (d, right)])
func 有効な間だけ矢印キーになる(key: UInt16, arrow: UInt16) {
    var open = filter(isEnabled: true)
    #expect(open.press(key) == .replace(arrow))
    #expect(open.press(key, isRepeat: true) == .replace(arrow))
    #expect(open.release(key) == .replace(arrow))

    var closed = filter(isEnabled: false)
    #expect(closed.press(key) == .pass)
    #expect(closed.press(key, isRepeat: true) == .pass)
    #expect(closed.release(key) == .pass)
}

@Test func ほかの文字と修飾キーつきはそのまま通す() {
    var open = filter(isEnabled: true)
    #expect(open.press(f) == .pass)
    #expect(open.press(enter) == .pass)
    #expect(open.press(s, isRepeat: false, hasModifier: true, at: 1) == .pass)
}

@Test(arguments: [36, 76, 49, 53] as [UInt16])
func 決定や取り消しの直後は文字のまま通す(key: UInt16) {
    var open = filter(isEnabled: true)
    #expect(open.press(key, at: 10) == .pass)
    #expect(open.press(s, at: 10.2) == .pass)
    #expect(open.release(s) == .pass)
    #expect(open.press(s, at: 10.6) == .replace(down), "子のメニューを開いただけなら、また使える")
}

@Test func 押したままのラベルの文字は捨てる() {
    var open = filter(isEnabled: true)
    #expect(open.press(s, isRepeat: true) == .drop)
    #expect(open.release(s) == .pass)
    #expect(open.press(s) == .replace(down))
}

@Test func 押している間に無効になったら離すまで捨てる() {
    var open = filter(isEnabled: true)
    #expect(open.press(s) == .replace(down))
    open.isEnabled = false
    #expect(open.press(s, isRepeat: true) == .drop)
    #expect(open.release(s) == .replace(down), "矢印キーを離したことは伝える")
    #expect(open.press(s) == .pass)
}

@Test func 決定や取り消しの直後は押したままの矢印も捨てる() {
    var open = filter(isEnabled: true)
    #expect(open.press(s, at: 10) == .replace(down))
    #expect(open.press(enter, at: 10.1) == .pass)
    #expect(open.press(s, isRepeat: true, at: 10.2) == .drop)
    #expect(open.release(s) == .replace(down))
}

@Test func 置き換えたキーが押されているかが分かる() {
    var open = filter(isEnabled: true)
    _ = open.press(f)
    #expect(!open.isHolding)
    _ = open.press(s)
    _ = open.press(d)
    _ = open.release(s)
    #expect(open.isHolding)
    _ = open.release(d)
    #expect(!open.isHolding)
}

@Test func 捨てたキーは離すまで受け取り続ける() {
    var open = filter(isEnabled: true)
    #expect(open.press(f, isRepeat: true) == .drop)
    open.isEnabled = false
    #expect(open.isHolding)
    #expect(open.press(f, isRepeat: true) == .drop)
    #expect(open.release(f) == .pass)
    #expect(!open.isHolding)
}

@Test func 新しいキーを打つと捨てたキーを忘れる() {
    var open = filter(isEnabled: false)
    #expect(open.press(f, isRepeat: true) == .drop)
    #expect(open.press(enter) == .pass)
    #expect(!open.isHolding)
}

@Test func 押したことを伝えていないキーは離したことも伝えない() {
    var open = filter(isEnabled: true)
    open.swallow([enter, s])
    #expect(open.isHolding)
    #expect(open.press(enter, isRepeat: true) == .drop)
    #expect(open.release(enter) == .drop)
    #expect(open.isHolding, "もう1つが残っている")
    #expect(open.release(s) == .drop)
    #expect(!open.isHolding)
    #expect(open.press(enter) == .pass)
    #expect(open.release(enter) == .pass)
}

@Test func 離した知らせが届かなくても次に押したキーは伝える() {
    var open = filter(isEnabled: false)
    open.swallow([enter])
    #expect(open.press(enter) == .pass)
    #expect(open.release(enter) == .pass)
    #expect(!open.isHolding)
}

@Test func 別のキーを打つと受け取ったままのキーを忘れる() {
    var open = filter(isEnabled: false)
    open.swallow([enter, s])
    #expect(open.press(f) == .pass)
    #expect(!open.isHolding)
}
