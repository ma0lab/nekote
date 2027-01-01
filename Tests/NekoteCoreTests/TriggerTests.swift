import Testing
@testable import NekoteCore

@Test func 起動のしかたを読む() {
    #expect(Trigger("double rightcmd") == .doubleTap(.rightcmd))
    #expect(Trigger("Double  RightCmd") == .doubleTap(.rightcmd))
    #expect(Trigger("shift+cmd+space") == .combination(Hotkey("shift+cmd+space")!))
    for text in ["", "double", "double cmd", "double rightcmd rightcmd", "rightcmd"] { #expect(Trigger(text) == nil) }
}

/// 押した時刻と離した時刻の組を順に渡し、2回押しと判定された回数を返す。
private func count(_ taps: [(Double, Double)]) -> Int {
    var detector = DoubleTap()
    return taps.filter { press, release in
        detector.press(at: press)
        return detector.release(at: release)
    }.count
}

@Test func 短い2回押しだけを数える() {
    #expect(count([(0, 0.1), (0.25, 0.35)]) == 1)
    #expect(count([(0, 0.1)]) == 0)
    #expect(count([(0, 0.1), (0.5, 0.6)]) == 0, "間が空きすぎ")
    #expect(count([(0, 0.1), (0.25, 0.8)]) == 0, "2回目が長押し")
    #expect(count([(0, 0.5), (0.6, 0.7)]) == 0, "1回目が長押し")
}

@Test func 続けて押しても2回ごとに1度だけ反応する() {
    #expect(count([(0, 0.1), (0.2, 0.3), (0.4, 0.5)]) == 1)
    #expect(count([(0, 0.1), (0.2, 0.3), (0.4, 0.5), (0.6, 0.7)]) == 2)
}

@Test func 間が空いた2回目は新しい1回目になる() {
    #expect(count([(0, 0.1), (0.5, 0.6), (0.7, 0.8)]) == 1)
}

@Test func 途中で別のキーを押したら数え直す() {
    var detector = DoubleTap()
    detector.press(at: 0)
    let first = detector.release(at: 0.1)
    detector.reset()
    detector.press(at: 0.2)
    let second = detector.release(at: 0.3)
    #expect(!first && !second)
}
