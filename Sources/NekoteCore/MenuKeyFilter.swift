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

    public init() {}

    /// 矢印に置き換えたキーが、まだ押されている。
    public var isReplacing: Bool { held.contains { $0.key != $0.value } }

    public mutating func press(_ keyCode: UInt16, isRepeat: Bool, hasModifier: Bool, at time: TimeInterval) -> Action {
        if isRepeat {
            // 初めから押されているのは、ラベルの最後の文字
            guard let sent = held[keyCode] else { return .drop }
            if sent == keyCode { return .pass }
            return isEnabled && time >= pausedUntil ? .replace(sent) : .drop
        }
        held[keyCode] = keyCode
        guard isEnabled, !hasModifier else { return .pass }
        if Keys.closing.contains(keyCode) { pausedUntil = time + Self.pause }
        guard time >= pausedUntil, let arrow = Keys.arrows[keyCode] else { return .pass }
        held[keyCode] = arrow
        return .replace(arrow)
    }

    public mutating func release(_ keyCode: UInt16) -> Action {
        guard let sent = held.removeValue(forKey: keyCode), sent != keyCode else { return .pass }
        return .replace(sent)
    }
}
