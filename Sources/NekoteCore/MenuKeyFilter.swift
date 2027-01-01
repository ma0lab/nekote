import Foundation

/// 有効な間、WASD を矢印キーとして扱う。
public struct MenuKeyFilter {
    public enum Action: Equatable {
        case pass, drop
        case replace(UInt16)
    }

    /// 決定や取り消しのあと、メニューが消えたと分かるまでの時間（秒）。その間に打った文字は、次の入力かもしれない。
    static let pause: TimeInterval = 0.5

    public var isEnabled = false
    private var pausedUntil: TimeInterval = 0
    /// 押されているキーと、代わりに送ったキー
    private var held: [UInt16: UInt16] = [:]
    /// 繰り返しを捨てたキー。離されるまで覚えておく。
    private var dropped: Set<UInt16> = []
    /// 押したことをアプリに伝えていないキー。離したことも伝えない。
    private var swallowed: Set<UInt16> = []

    public init() {}

    /// 矢印に置き換えたキーか、捨てているキーが、まだ押されている。今やめると、続きがアプリに届いてしまう。
    public var isHolding: Bool {
        !dropped.isEmpty || !swallowed.isEmpty || held.contains { $0.key != $0.value }
    }

    /// keys は、ほかで受け取って、まだ離されていないキー。
    public mutating func swallow(_ keys: Set<UInt16>) { swallowed.formUnion(keys) }

    public mutating func press(_ keyCode: UInt16, isRepeat: Bool, hasModifier: Bool, at time: TimeInterval) -> Action {
        if isRepeat {
            // 初めから押されているのは、ラベルの最後の文字
            guard let sent = held[keyCode] else {
                dropped.insert(keyCode)
                return .drop
            }
            if sent == keyCode { return .pass }
            return isEnabled && time >= pausedUntil ? .replace(sent) : .drop
        }
        // 離したことが届かなくても、新しいキーが打たれれば、前のキーの繰り返しは止まっている
        dropped = []
        swallowed = []
        held[keyCode] = keyCode
        guard isEnabled, !hasModifier else { return .pass }
        if Keys.closing.contains(keyCode) { pausedUntil = time + Self.pause }
        guard time >= pausedUntil, let arrow = Keys.arrows[keyCode] else { return .pass }
        held[keyCode] = arrow
        return .replace(arrow)
    }

    public mutating func release(_ keyCode: UInt16) -> Action {
        dropped.remove(keyCode)
        let sent = held.removeValue(forKey: keyCode)
        if swallowed.remove(keyCode) != nil { return .drop }
        guard let sent, sent != keyCode else { return .pass }
        return .replace(sent)
    }
}
