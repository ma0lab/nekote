import CoreGraphics
import Testing
@testable import NekoteCore

/// 縦に並んだ部品
private func column(_ rows: Range<Int>) -> [CGRect] {
    rows.map { CGRect(x: 0, y: $0 * 20, width: 100, height: 20) }
}

private extension ScreenWatch {
    mutating func saw(_ frames: [CGRect], at time: Double) -> Next { saw(frames, isTyping: false, at: time) }

    /// 0.2秒の時点で、ラベルを出したところ
    static func shown(_ frames: [CGRect]) -> ScreenWatch {
        var watch = ScreenWatch(at: 0)
        _ = watch.saw(frames, at: 0.1)
        _ = watch.saw(frames, at: 0.2)
        return watch
    }
}

@Test func 二回続けて同じならラベルを出す() {
    var watch = ScreenWatch(at: 0)
    #expect(watch.saw(column(0..<10), at: 0.1) == .wait)
    #expect(watch.saw(column(0..<11), at: 0.2) == .wait, "まだ動いている")
    #expect(watch.interval == 0.1)
    #expect(watch.saw(column(0..<11), at: 0.3) == .show)
    #expect(watch.interval == 0.5)
}

@Test func 動き続けても1秒たったら出す() {
    var watch = ScreenWatch(at: 0)
    for step in 1...9 {
        #expect(watch.saw(column(step..<step + 10), at: Double(step) / 10) == .wait)
    }
    #expect(watch.saw(column(20..<30), at: 1) == .show)
}

@Test func 何もない画面でも落ち着いたと見分ける() {
    var watch = ScreenWatch(at: 0)
    #expect(watch.saw([], at: 0.1) == .wait)
    #expect(watch.saw([], at: 0.2) == .show)
}

@Test func 少し変わっただけなら出したままにする() {
    var watch = ScreenWatch.shown(column(0..<10))
    #expect(watch.saw(column(0..<10), at: 0.7) == .keep)
    #expect(watch.saw(column(0..<12), at: 1.2) == .keep)
    #expect(watch.saw(column(0..<13), at: 1.7) == .hide)
}

@Test func 大きく変わったら消して落ち着いてから出し直す() {
    var watch = ScreenWatch.shown(column(0..<10))
    #expect(watch.saw(column(30..<40), at: 3) == .hide)
    #expect(watch.interval == 0.1)
    #expect(watch.saw(column(30..<42), at: 3.1) == .wait, "待つ時間は、消したときから数え直す")
    #expect(watch.saw(column(30..<42), at: 3.2) == .show)
    #expect(watch.saw(column(30..<42), at: 3.7) == .keep)
}

@Test func 打っている途中では出し直さない() {
    var watch = ScreenWatch.shown(column(0..<10))
    #expect(watch.saw(column(30..<40), isTyping: true, at: 0.7) == .keep)
    #expect(watch.saw(column(30..<40), isTyping: false, at: 1.2) == .hide, "打つのをやめたら出し直す")
}

@Test func 押してから5秒たったら見るのをやめる() {
    var watch = ScreenWatch.shown(column(0..<10))
    #expect(watch.saw(column(0..<10), at: 4.9) == .keep)
    #expect(watch.saw(column(30..<40), at: 5.1) == .end)
}
