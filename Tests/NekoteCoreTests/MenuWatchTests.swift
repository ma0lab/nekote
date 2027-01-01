import Testing
@testable import NekoteCore

private let menu = 10, old = 5

/// 時刻 0 にメニューが開いた知らせを受けたところ
private func opened(ignored: Set<Int> = [], hasSearch: Bool = false) -> MenuWatch {
    var watch = MenuWatch(ignored: ignored)
    _ = watch.opened(hasSearch: hasSearch, at: 0)
    return watch
}

private extension MenuWatch {
    mutating func saw(_ windows: Set<Int>, isItemFocused: Bool = false, at time: Double) -> Next {
        saw(windows: windows, isItemFocused: isItemFocused, at: time)
    }
}

@Test func 画面に出るまでは無効() {
    var watch = MenuWatch(ignored: [])
    #expect(!watch.isOpened)
    let isFirst = watch.opened(hasSearch: false, at: 0)
    #expect(isFirst)
    #expect(watch.isOpened)
    #expect(!watch.isEnabled)
    #expect(watch.saw([], at: 0.01) == .check(after: 0.03))
    #expect(!watch.isEnabled)
    #expect(watch.saw([menu], at: 0.04) == .check(after: 0.1))
    #expect(watch.isEnabled)
    let isFirstAgain = watch.opened(hasSearch: false, at: 1)
    #expect(!isFirstAgain, "確かめ始めるのは最初の1回だけ")
    #expect(watch.isEnabled)
}

@Test func しばらく待っても画面に出なければ終わる() {
    var watch = opened()
    #expect(watch.saw([], at: 0.29) == .check(after: 0.03))
    #expect(watch.saw([], at: 0.32) == .end)
    #expect(!watch.isEnabled)
}

@Test func 押す前からある窓は数えない() {
    var watch = opened(ignored: [old])
    #expect(watch.needsFocus(windows: [old]))
    #expect(watch.saw([old], at: 0.01) == .check(after: 0.03))
    #expect(!watch.isEnabled)
    #expect(watch.saw([old, menu], at: 0.04) == .check(after: 0.1))
    #expect(watch.isEnabled)
    #expect(watch.saw([old], at: 0.14) == .end)
}

@Test func 窓が消えたらフォーカスがあっても終わる() {
    var watch = opened()
    _ = watch.saw([menu], at: 0.01)
    #expect(!watch.needsFocus(windows: []))
    #expect(watch.saw([], isItemFocused: true, at: 0.1) == .end)
    #expect(!watch.isEnabled)
}

@Test func 窓のないWebのメニューはフォーカスで見分ける() {
    var watch = opened()
    #expect(watch.needsFocus(windows: []))
    #expect(watch.saw([], isItemFocused: true, at: 0.01) == .check(after: 0.1))
    #expect(watch.isEnabled)
    #expect(watch.saw([], at: 0.11) == .end, "一度出たら、消えたときに待たない")
    #expect(!watch.isEnabled)
}

@Test func 検索欄のあるメニューが一度でも開いたら無効のまま() {
    var watch = opened()
    _ = watch.saw([menu], at: 0.01)
    _ = watch.opened(hasSearch: true, at: 1)
    #expect(!watch.isEnabled)
    _ = watch.opened(hasSearch: false, at: 2)
    #expect(watch.saw([menu], at: 2.1) == .check(after: 0.1))
    #expect(!watch.isEnabled)
}
