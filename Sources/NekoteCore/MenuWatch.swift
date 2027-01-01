import Foundation

/// ラベルで開いたメニューが、画面に出ているかを見分ける。
public struct MenuWatch {
    public enum Next: Equatable {
        case check(after: TimeInterval)
        case end
    }

    /// 開いた知らせから、画面に出るまで待つ時間（秒）
    static let appearLimit: TimeInterval = 0.3

    /// 押す前から出ている窓。ラベルで開いたメニューではない。
    private let ignored: Set<Int>
    private var openedAt: TimeInterval?
    private var hasSearch = false
    private var hadWindow = false
    private var isShown = false

    public init(ignored: Set<Int>) {
        self.ignored = ignored
    }

    public var isOpened: Bool { openedAt != nil }
    /// 検索欄のあるメニューが一度でも開いたら、全部閉じるまで文字を打てるようにしておく。
    public var isEnabled: Bool { isShown && !hasSearch }

    /// 最初の1回だけ true を返す。そのときは、すぐに画面を確かめる。
    public mutating func opened(hasSearch: Bool, at time: TimeInterval) -> Bool {
        if hasSearch { self.hasSearch = true }
        guard openedAt == nil else { return false }
        openedAt = time
        return true
    }

    /// Web ページが自分で描いたメニューは窓にならないので、フォーカスで見分ける。
    public func needsFocus(windows: Set<Int>) -> Bool {
        !hadWindow && windows.isSubset(of: ignored)
    }

    public mutating func saw(windows: Set<Int>, isItemFocused: Bool, at time: TimeInterval) -> Next {
        let wasShown = isShown
        let hasWindow = !windows.isSubset(of: ignored)
        isShown = hasWindow || (!hadWindow && isItemFocused)
        if hasWindow { hadWindow = true }
        if isShown { return .check(after: 0.1) }
        guard !wasShown, let openedAt, time - openedAt <= Self.appearLimit else { return .end }
        return .check(after: 0.03)
    }
}
