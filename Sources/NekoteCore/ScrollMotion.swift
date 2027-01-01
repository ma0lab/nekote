import CoreGraphics
import Foundation

/// WASD の押し方から、スクロールする量を決める。右と下が正。
public struct ScrollMotion {
    /// 1回押すと動く距離
    static let step: CGFloat = 60
    /// 押し続けている間の、1秒あたりの距離
    static let speed: CGFloat = 1200
    /// 残りの距離を縮める割合（1秒あたり）。大きく動くときに、初めを速く、終わりをゆっくりにする。
    static let ease: CGFloat = 15

    private struct Axis {
        /// 押した分で、まだ動いていない距離
        var remaining: CGFloat = 0
        private var fraction: CGFloat = 0

        mutating func advance(by time: CGFloat, direction: CGFloat) -> Int {
            var distance = direction * ScrollMotion.speed * time
            if remaining != 0 {
                let fastest = max(ScrollMotion.speed * time, abs(remaining) * min(1, ScrollMotion.ease * time))
                distance = min(abs(remaining), fastest) * (remaining < 0 ? -1 : 1)
                remaining -= distance
            }
            let total = distance + fraction
            let whole = total.rounded(.toNearestOrAwayFromZero)
            fraction = total - whole
            return Int(whole)
        }
    }

    private var horizontal = Axis()
    private var vertical = Axis()
    private var held: Set<UInt16> = []

    public init() {}

    public var isMoving: Bool { !held.isEmpty || isCatchingUp }
    private var isCatchingUp: Bool { horizontal.remaining != 0 || vertical.remaining != 0 }

    /// leap があれば、その距離を一度に動く。
    public mutating func press(_ keyCode: UInt16, isRepeat: Bool, leap: CGSize?) {
        guard let direction = Keys.directions[keyCode], !held.contains(keyCode) else { return }
        if let leap {
            if isRepeat, isCatchingUp { return }
            move(CGVector(dx: direction.dx * leap.width, dy: direction.dy * leap.height))
        } else {
            held.insert(keyCode)
            if !isRepeat { move(CGVector(dx: direction.dx * Self.step, dy: direction.dy * Self.step)) }
        }
    }

    public mutating func release(_ keyCode: UInt16) { held.remove(keyCode) }

    /// 前に呼んでから time 秒の間に、動く量。
    public mutating func advance(by time: TimeInterval) -> (x: Int, y: Int) {
        let directions = held.compactMap { Keys.directions[$0] }
        return (horizontal.advance(by: time, direction: directions.reduce(0) { $0 + $1.dx }),
                vertical.advance(by: time, direction: directions.reduce(0) { $0 + $1.dy }))
    }

    private mutating func move(_ distance: CGVector) {
        horizontal.remaining += distance.dx
        vertical.remaining += distance.dy
    }
}
