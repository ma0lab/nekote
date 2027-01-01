import CoreGraphics
import Testing
@testable import NekoteCore

private let w: UInt16 = 13, a: UInt16 = 0, s: UInt16 = 1, d: UInt16 = 2, f: UInt16 = 3
private let frame = 1.0 / 60
private let page = CGSize(width: 400, height: 300)

private extension ScrollMotion {
    mutating func press(_ keyCode: UInt16) { press(keyCode, isRepeat: false, leap: nil) }

    /// 時間がたつまでに動いた量の合計。
    mutating func run(for seconds: Double) -> [Int] {
        (0..<Int((seconds / frame).rounded())).reduce([0, 0]) { sum, _ in
            let moved = advance(by: frame)
            return [sum[0] + moved.x, sum[1] + moved.y]
        }
    }
}

@Test(arguments: [(w, [0, -60]), (a, [-60, 0]), (s, [0, 60]), (d, [60, 0])])
func 短く押すと決まった距離だけ動いて止まる(key: UInt16, expected: [Int]) {
    var motion = ScrollMotion()
    motion.press(key)
    #expect(motion.isMoving)
    motion.release(key)
    #expect(motion.run(for: 1) == expected)
    #expect(!motion.isMoving)
}

@Test func 押し続けると離すまで動く() {
    var motion = ScrollMotion()
    motion.press(s)
    #expect(abs(motion.run(for: 1)[1] - 1200) <= 1)
    motion.press(s, isRepeat: true, leap: nil)
    #expect(abs(motion.run(for: 1)[1] - 1200) <= 1, "繰り返しでは速くならない")
    motion.release(s)
    #expect(motion.run(for: 1) == [0, 0])
    #expect(!motion.isMoving)
}

@Test func 二つ押すと斜めに動き反対どうしは止まる() {
    var motion = ScrollMotion()
    motion.press(s)
    motion.press(d)
    let moved = motion.run(for: 0.5)
    #expect(moved[0] > 500 && moved[1] > 500)
    motion.press(a)
    _ = motion.run(for: 0.5)
    #expect(motion.run(for: 0.5)[0] == 0)
}

@Test(arguments: [(w, [0, -300]), (a, [-400, 0]), (s, [0, 300]), (d, [400, 0])])
func 大きく動くときは一度だけその距離を動く(key: UInt16, expected: [Int]) {
    var motion = ScrollMotion()
    motion.press(key, isRepeat: false, leap: page)
    #expect(motion.run(for: 1) == expected)
    #expect(!motion.isMoving, "離していなくても止まる")
}

@Test func 大きく動くキーの繰り返しは前の分が終わってから効く() {
    var motion = ScrollMotion()
    motion.press(s, isRepeat: false, leap: page)
    motion.press(s, isRepeat: true, leap: page)
    #expect(motion.run(for: 1) == [0, 300])
    motion.press(s, isRepeat: true, leap: page)
    #expect(motion.run(for: 1) == [0, 300])
}

@Test func 押している途中でShiftを離すとふつうに動き続ける() {
    var motion = ScrollMotion()
    motion.press(s, isRepeat: false, leap: page)
    _ = motion.run(for: 1)
    motion.press(s, isRepeat: true, leap: nil)
    #expect(motion.isMoving)
    #expect(abs(motion.run(for: 1)[1] - 1200) <= 1)
    motion.release(s)
    #expect(!motion.isMoving)
}

@Test func ほかのキーでは動かない() {
    var motion = ScrollMotion()
    motion.press(f)
    #expect(!motion.isMoving)
}
