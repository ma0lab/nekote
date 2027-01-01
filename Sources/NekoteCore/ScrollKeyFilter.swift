/// スクロール中に受け取るキーを決める。終えたあとは、押したままのキーの続きだけを捨てる。
public struct ScrollKeyFilter {
    public enum Action: Equatable {
        case pass, drop
        /// 受け取って、スクロールに使う
        case take(isNew: Bool)
        /// そのまま通して、スクロールを終える
        case shortcut
    }

    public private(set) var isStopped = false
    /// 受け取ったまま、まだ離されていないキー
    private var swallowed: Set<UInt16>

    /// swallowed は、スクロールを始める前に受け取って、まだ離されていないキー。
    public init(swallowed: Set<UInt16>) { self.swallowed = swallowed }

    /// もう捨てるものがない。
    public var isFinished: Bool { isStopped && swallowed.isEmpty }

    public mutating func stop() { isStopped = true }

    public mutating func press(_ keyCode: UInt16, isRepeat: Bool, hasModifier: Bool) -> Action {
        if isRepeat, swallowed.contains(keyCode) { return isStopped ? .drop : .take(isNew: false) }
        if isStopped {
            // 離したことが届かないことがある。残しておくと、次に打った同じキーの続きを捨ててしまう
            if !isRepeat { swallowed = [] }
            return .pass
        }
        if hasModifier {
            swallowed.remove(keyCode)
            return .shortcut
        }
        swallowed.insert(keyCode)
        return .take(isNew: true)
    }

    public mutating func release(_ keyCode: UInt16) -> Action {
        swallowed.remove(keyCode) == nil ? .pass : .drop
    }
}
