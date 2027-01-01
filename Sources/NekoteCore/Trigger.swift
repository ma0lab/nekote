import Foundation

/// 起動のしかた。`shift+cmd+space` のような組み合わせか、`double rightcmd` のような2回押し。
public enum Trigger: Equatable {
    case combination(Hotkey)
    case doubleTap(ModifierKey)

    public init?(_ text: String) {
        let words = text.lowercased().split(whereSeparator: \.isWhitespace)
        if words.first == "double" {
            guard words.count == 2, let key = ModifierKey(rawValue: String(words[1])) else { return nil }
            self = .doubleTap(key)
        } else {
            guard let hotkey = Hotkey(text) else { return nil }
            self = .combination(hotkey)
        }
    }

    /// 設定ファイルに書く形。
    public var text: String {
        switch self {
        case .combination(let hotkey): hotkey.text
        case .doubleTap(let key): "double \(key.rawValue)"
        }
    }
}

public enum ModifierKey: String, CaseIterable {
    case leftcmd, rightcmd, leftshift, rightshift, leftoption, rightoption, leftctrl, rightctrl

    public var keyCode: UInt16 {
        switch self {
        case .leftcmd: 55
        case .rightcmd: 54
        case .leftshift: 56
        case .rightshift: 60
        case .leftoption: 58
        case .rightoption: 61
        case .leftctrl: 59
        case .rightctrl: 62
        }
    }

    /// 画面に出す形。
    public var name: String {
        let isLeft = rawValue.hasPrefix("left")
        return (isLeft ? Language.text("Left", "左") : Language.text("Right", "右")) + " " + modifier.symbols
    }

    public var modifier: Hotkey.Modifiers {
        switch self {
        case .leftcmd, .rightcmd: .command
        case .leftshift, .rightshift: .shift
        case .leftoption, .rightoption: .option
        case .leftctrl, .rightctrl: .control
        }
    }
}

/// 修飾キーの2回押しを見分ける。長押しや、ほかのキーとの組み合わせは数えない。
public struct DoubleTap {
    /// 1回の押している時間と、1回目から2回目までの間の上限（秒）
    static let limit: TimeInterval = 0.3

    private var pressedAt: TimeInterval?
    private var firstTapAt: TimeInterval?

    public init() {}

    public mutating func press(at time: TimeInterval) {
        if let firstTapAt, time - firstTapAt > Self.limit { self.firstTapAt = nil }
        pressedAt = time
    }

    /// 2回目を離したときに true を返す。
    public mutating func release(at time: TimeInterval) -> Bool {
        guard let pressedAt, time - pressedAt <= Self.limit else {
            reset()
            return false
        }
        if firstTapAt != nil {
            reset()
            return true
        }
        self.pressedAt = nil
        firstTapAt = time
        return false
    }

    public mutating func reset() {
        pressedAt = nil
        firstTapAt = nil
    }
}
