/// メニューの項目に付いているキー。値は、アクセシビリティ API から読んだまま。
///
/// メニューには、⌥ などを押している間だけ出る項目も混ざっている。「再起動」のように、確認なしで動くものがあるので、
/// 名前（confirmed）とキー（isOnlyModifiers、skipsConfirmation）で見分けて除く。
/// kAXMenuItemPrimaryUIElementAttribute は、どの項目も自分自身を返すので、見分けるのに使えない。
public struct MenuKey {
    private let key: String?
    /// 読んだままのキー。画面に出せないキーも比べられるように、残しておく。
    private let character: String
    private let glyph: Int?
    private let modifiers: Int

    /// 文字では表せないキー。番号は、Carbon の Menus.h にある記号の番号。
    private static let glyphs = [
        0x02: "⇥", 0x03: "⇤", 0x04: "⌤", 0x09: "Space", 0x0A: "⌦", 0x0B: "↩", 0x0C: "↩", 0x17: "⌫", 0x1B: "⎋",
        0x62: "⇞", 0x64: "←", 0x65: "→", 0x66: "↖", 0x68: "↑", 0x69: "↘", 0x6A: "↓", 0x6B: "⇟",
    ]

    public init(character: String?, glyph: Int?, modifiers: Int?) {
        let printable = character?.uppercased().filter { $0.unicodeScalars.allSatisfy(Self.isPrintable) } ?? ""
        key = glyph.flatMap { Self.glyphs[$0] } ?? (printable.isEmpty ? nil : printable)
        self.character = character?.uppercased() ?? ""
        self.glyph = glyph
        self.modifiers = modifiers ?? 0
    }

    /// 画面に出す形。キーがないか、読めなければ nil。
    public var text: String? {
        guard let key else { return nil }
        // ⌘ だけは、付かないときに印がある
        let all: [(bit: Int, isOnWhenSet: Bool, modifier: Hotkey.Modifiers)] = [
            (1, true, .shift), (2, true, .option), (4, true, .control), (8, false, .command),
        ]
        let held = all.filter { (modifiers & $0.bit != 0) == $0.isOnWhenSet }.map(\.modifier)
        return (modifiers & 16 != 0 ? "fn " : "") + Hotkey.Modifiers(held).symbols + key
    }

    /// 修飾キーだけが付いている。それを押している間だけ出る項目。
    public var isOnlyModifiers: Bool { character.isEmpty && glyph == nil && modifiers & 7 != 0 }

    /// 同じことを、確認してからする項目の名前。これが同じメニューにあれば、title は、確認なしで動く。
    public static func confirmed(_ title: String) -> [String] { [title + "…", title + "..."] }

    /// 直前に並ぶ、確認を出す項目のキーに、修飾キーを足したもの。「強制終了…」と「Safariを強制終了」のように、名前が違っても分かる。
    /// 隠れていない項目も除くことがあるが、確認なしで動くものを残すよりよい。
    public func skipsConfirmation(title: String, after previous: MenuKey, title previousTitle: String) -> Bool {
        func asks(_ title: String) -> Bool { title.hasSuffix("…") || title.hasSuffix("...") }
        let added = modifiers ^ previous.modifiers
        return character == previous.character && glyph == previous.glyph
            && added != 0 && added & ~7 == 0 && added & previous.modifiers == 0
            && asks(previousTitle) && !asks(title)
    }

    /// 矢印や F1 などは、画面に出せない私用の番号で届く。
    private static func isPrintable(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value > 0x20 && scalar.value != 0x7F && !(0xE000...0xF8FF).contains(scalar.value)
    }
}
