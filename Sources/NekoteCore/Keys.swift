import CoreGraphics

/// キーの物理的な位置（キーコード）と名前の対応。入力ソースに左右されない。
public enum Keys {
    public static let letters: [Character: UInt16] = [
        "A": 0, "S": 1, "D": 2, "F": 3, "H": 4, "G": 5, "Z": 6, "X": 7, "C": 8, "V": 9,
        "B": 11, "Q": 12, "W": 13, "E": 14, "R": 15, "Y": 16, "T": 17, "O": 31, "U": 32,
        "I": 34, "P": 35, "L": 37, "J": 38, "K": 40, "N": 45, "M": 46,
        "1": 18, "2": 19, "3": 20, "4": 21, "5": 23, "6": 22, "7": 26, "8": 28, "9": 25, "0": 29,
        ";": 41, ",": 43, ".": 47, "/": 44,
    ]
    public static let tab: UInt16 = 48
    public static let space: UInt16 = 49
    public static let escape: UInt16 = 53
    public static let delete: UInt16 = 51
    public static let keypadSlash: UInt16 = 75
    static let slashes: Set<UInt16> = [letters["/"]!, keypadSlash]
    /// 1〜9。パレットで、⌘ と一緒に打つ。
    static let digits = Set("123456789".compactMap { letters[$0] })
    public static let up: UInt16 = 126
    public static let down: UInt16 = 125
    /// return と、テンキーの enter
    public static let returns: Set<UInt16> = [36, 76]
    /// メニューで、決定か取り消しになるキー
    static let closing = returns.union([space, escape])
    /// W・A・S・D と、上・左・下・右の矢印キー
    static let arrows: [UInt16: UInt16] = [13: up, 0: 123, 1: down, 2: 124]
    /// W・A・S・D と、スクロールする向き（右と下が正）
    static let directions: [UInt16: CGVector] = [
        13: CGVector(dx: 0, dy: -1), 0: CGVector(dx: -1, dy: 0), 1: CGVector(dx: 0, dy: 1), 2: CGVector(dx: 1, dy: 0),
    ]

    private static let characters = Dictionary(uniqueKeysWithValues: letters.map { ($1, $0) })

    public static func character(for keyCode: UInt16) -> Character? {
        characters[keyCode]
    }
}

/// 起動キー。`shift+cmd+space` のように書く。
public struct Hotkey: Equatable {
    public struct Modifiers: OptionSet, Equatable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let command = Modifiers(rawValue: 1)
        public static let shift = Modifiers(rawValue: 2)
        public static let option = Modifiers(rawValue: 4)
        public static let control = Modifiers(rawValue: 8)

        public var symbols: String {
            let all: [(Modifiers, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
            return all.filter { contains($0.0) }.map(\.1).joined()
        }
    }

    public let keyCode: UInt16
    public let modifiers: Modifiers

    public init?(_ text: String) {
        var modifiers: Modifiers = []
        var keyCode: UInt16?
        for part in text.lowercased().split(separator: "+", omittingEmptySubsequences: false) {
            switch part.trimmingCharacters(in: .whitespaces) {
            case "cmd", "command": modifiers.insert(.command)
            case "shift": modifiers.insert(.shift)
            case "opt", "option", "alt": modifiers.insert(.option)
            case "ctrl", "control": modifiers.insert(.control)
            case let name:
                guard keyCode == nil else { return nil }
                if name == "space" {
                    keyCode = Keys.space
                } else if name.count == 1, let code = Keys.letters[Character(name.uppercased())] {
                    keyCode = code
                } else {
                    return nil
                }
            }
        }
        // 修飾キーなし・Shift だけは、普段の文字入力を奪うので受け付けない
        guard let keyCode, !modifiers.subtracting(.shift).isEmpty else { return nil }
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// 実際に押されたキーから作る。起動キーにできない組み合わせなら nil。
    public init?(keyCode: UInt16, modifiers: Modifiers) {
        self.init(Self.write(keyCode: keyCode, modifiers: modifiers))
    }

    /// 設定ファイルに書く形。
    public var text: String { Self.write(keyCode: keyCode, modifiers: modifiers) }

    /// 画面に出す形。
    public var symbols: String { modifiers.symbols + Self.name(of: keyCode) }

    private static func name(of keyCode: UInt16) -> String {
        keyCode == Keys.space ? "Space" : Keys.character(for: keyCode).map(String.init) ?? ""
    }

    private static func write(keyCode: UInt16, modifiers: Modifiers) -> String {
        let names: [(Modifiers, String)] = [(.control, "ctrl"), (.option, "option"), (.shift, "shift"), (.command, "cmd")]
        return (names.filter { modifiers.contains($0.0) }.map(\.1) + [name(of: keyCode).lowercased()])
            .joined(separator: "+")
    }
}
