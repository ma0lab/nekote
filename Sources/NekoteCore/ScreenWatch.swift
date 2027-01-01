import CoreGraphics
import Foundation

/// 押したあとの画面が落ち着いてからラベルを出し、遅れて変わったら出し直すための見分け。
public struct ScreenWatch {
    public enum Next: Equatable {
        /// まだ動いているので、出さずに待つ
        case wait
        case show
        /// 出したままでよい
        case keep
        /// 大きく変わったので、消して、落ち着くのを待つ
        case hide
        /// 出したまま、見るのをやめる
        case end
    }

    /// 動き続ける画面でも、これだけ待ったらラベルを出す（秒）
    static let settleLimit: TimeInterval = 1
    /// ページの読み込みなどで遅れて変わるのを、押してから待つ時間（秒）
    static let watchLimit: TimeInterval = 5
    /// 前と同じ部品の割合が、これより少なければ、別の画面とみなす。時計や流れる文字だけでは出し直さない。
    static let sameShare = 0.8

    private let startedAt: TimeInterval
    /// 落ち着くのを待ち始めた時刻
    private var waitingSince: TimeInterval
    private var last: [CGRect]?
    private var isShown = false

    public init(at time: TimeInterval) {
        startedAt = time
        waitingSince = time
    }

    /// 次に画面を見るまでの時間（秒）
    public var interval: TimeInterval { isShown ? 0.5 : 0.1 }

    public mutating func saw(_ frames: [CGRect], isTyping: Bool, at time: TimeInterval) -> Next {
        guard isShown else {
            isShown = frames == last || time - waitingSince >= Self.settleLimit
            last = frames
            return isShown ? .show : .wait
        }
        if time - startedAt > Self.watchLimit { return .end }
        // 打っている途中で変えると、残りの文字が別のラベルになってしまう
        if isTyping || Self.isSame(frames, last ?? []) { return .keep }
        isShown = false
        last = frames
        waitingSince = time
        return .hide
    }

    private static func isSame(_ a: [CGRect], _ b: [CGRect]) -> Bool {
        let (a, b) = (Set(a.map(Key.init)), Set(b.map(Key.init)))
        return Double(a.intersection(b).count) >= Double(a.union(b).count) * sameShare
    }

    private struct Key: Hashable {
        let x, y, width, height: CGFloat

        init(_ frame: CGRect) {
            (x, y, width, height) = (frame.minX, frame.minY, frame.width, frame.height)
        }
    }
}
