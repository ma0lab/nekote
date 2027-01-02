import Testing
@testable import NekoteCore

@Test(arguments: [
    ("s", nil, 0, "⌘S"), ("S", nil, 1, "⇧⌘S"), ("F", nil, 4, "⌃⌘F"), ("V", nil, 3, "⌥⇧⌘V"), ("X", nil, 8, "X"), ("F", nil, 24, "fn F"),
    (",", nil, nil, "⌘,"), (nil, 0x64, 2, "⌥⌘←"), ("\u{8}", 0x17, 0, "⌘⌫"), (" ", 0x09, 12, "⌃Space"),
] as [(String?, Int?, Int?, String)])
func ショートカットをメニューと同じ記号で書く(character: String?, glyph: Int?, modifiers: Int?, text: String) {
    #expect(MenuKey(character: character, glyph: glyph, modifiers: modifiers).text == text)
}

@Test(arguments: [(nil, nil), ("", nil), ("\u{F704}", nil), (nil, 0x99), ("\u{1B}", 0)] as [(String?, Int?)])
func 読めないショートカットは出さない(character: String?, glyph: Int?) {
    #expect(MenuKey(character: character, glyph: glyph, modifiers: 0).text == nil)
}

@Test func 修飾キーを押している間だけ出る項目を見分ける() {
    func isHidden(_ character: String?, _ glyph: Int?, _ modifiers: Int?) -> Bool {
        MenuKey(character: character, glyph: glyph, modifiers: modifiers).isOnlyModifiers
    }
    #expect(isHidden(nil, nil, 10), "⌥ で出る「再起動」")
    #expect(isHidden("", nil, 1))
    #expect(!isHidden(nil, nil, 0), "ショートカットのない、普通の項目")
    #expect(!isHidden(nil, nil, 8))
    #expect(!isHidden(nil, nil, nil))
    #expect(!isHidden("W", nil, 2))
    #expect(!isHidden("\u{F704}", nil, 2), "画面に出せないだけで、キーはある")
}

@Test func 確認を出す項目の名前が分かる() {
    #expect(MenuKey.confirmed("再起動").contains("再起動…"))
    #expect(MenuKey.confirmed("Empty Trash").contains("Empty Trash..."))
}

@Test(arguments: [
    ("強制終了…", nil, 0x1B, 2, "Safariを強制終了", nil, 0x1B, 3, true), ("maoをログアウト…", "Q", nil, 1, "maoをログアウト", "Q", nil, 3, true),
    ("Empty Trash...", "\u{8}", 0x17, 1, "Empty Trash", "\u{8}", 0x17, 3, true),
    ("ロック画面", "Q", nil, 4, "maoをログアウト…", "Q", nil, 1, false), ("取り消す", "Z", nil, 0, "やり直す", "Z", nil, 1, false),
    ("閉じる", "W", nil, 0, "すべてを閉じる", "W", nil, 2, false), ("検索…", "F", nil, 0, "検索と置換…", "F", nil, 2, false),
    ("開く…", "O", nil, 0, "閉じる", "W", nil, 2, false), ("開く…", "O", nil, 1, "別の窓で開く", "O", nil, 2, false),
    ("開く…", "O", nil, 2, "別の窓で開く", "O", nil, 2, false), ("開く…", "O", nil, 8, "別の窓で開く", "O", nil, 2, false),
] as [(String, String?, Int?, Int, String, String?, Int?, Int, Bool)])
func 確認を出す項目の次に修飾キーを足して並ぶ項目を見分ける(
    previousTitle: String, previousCharacter: String?, previousGlyph: Int?, previousModifiers: Int,
    title: String, character: String?, glyph: Int?, modifiers: Int, isHidden: Bool
) {
    let previous = MenuKey(character: previousCharacter, glyph: previousGlyph, modifiers: previousModifiers)
    let key = MenuKey(character: character, glyph: glyph, modifiers: modifiers)
    #expect(key.skipsConfirmation(title: title, after: previous, title: previousTitle) == isHidden)
}
