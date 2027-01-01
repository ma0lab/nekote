import CoreGraphics
import Foundation
import Testing
@testable import NekoteCore

@Test func 書かれていない項目は既定になる() throws {
    let config = try Config.parse(Data(#"{"label": {"fontSize": 20}}"#.utf8))
    #expect(config.label.fontSize == 20)
    #expect(config.label.backgroundColor == Config().label.backgroundColor)
    #expect(config.hotkey == Config().hotkey)
}

@Test func 書き出した設定を読み戻せる() throws {
    #expect(try Config.parse(Config().encoded()) == Config())
}

@Test(arguments: [
    "{", #"{"hotkey": "a"}"#, #"{"labelCharacters": "A"}"#, #"{"labelCharacters": "aA"}"#,
    #"{"labelCharacters": "あい"}"#, #"{"label": {"textColor": "red"}}"#, #"{"label": {"fontSize": 0}}"#,
])
func 正しくない設定は受け付けない(text: String) {
    #expect(throws: Config.Invalid.self) { try Config.parse(Data(text.utf8)) }
}

@Test func 起動キーを読む() {
    #expect(Hotkey("shift+cmd+space")?.keyCode == 49)
    #expect(Hotkey("Shift + Cmd + Space")?.modifiers == [.shift, .command])
    #expect(Hotkey("ctrl+J")?.keyCode == 38)
    for text in ["", "space", "shift+a", "cmd", "cmd+a+b", "cmd+nope"] { #expect(Hotkey(text) == nil) }
}

@Test func 重なる部品をまとめて読む順に並べる() {
    let frames = [
        CGRect(x: 100, y: 50, width: 40, height: 20),
        CGRect(x: 10, y: 50, width: 40, height: 20),
        CGRect(x: 12, y: 51, width: 36, height: 18),
        CGRect(x: 10, y: 10, width: 40, height: 20),
    ]
    #expect(Layout.arrange(frames) == [3, 1, 0])
}

@Test func 文字の並びからプリセットを見分ける() {
    var config = Config()
    #expect(config.preset == .recommended)
    config.labelCharacters = "fjdkslagh"
    #expect(config.preset == .homeRow)
    config.labelCharacters = "ASDFGHJKL"
    #expect(config.preset == .custom)
    for preset in LabelPreset.allCases {
        if let characters = preset.characters { #expect(Config.isValid(labelCharacters: characters)) }
    }
}

@Test func 起動キーを書き出して読み戻せる() {
    for text in ["shift+cmd+space", "ctrl+option+j", "double rightcmd", "cmd+;"] {
        #expect(Trigger(text)?.text == text)
    }
    #expect(Hotkey("cmd+shift+space")?.symbols == "⇧⌘Space")
    #expect(Hotkey(keyCode: 49, modifiers: [.shift, .command])?.text == "shift+cmd+space")
    #expect(Hotkey(keyCode: 38, modifiers: .shift) == nil)
    #expect(Hotkey(keyCode: 122, modifiers: .command) == nil)
    #expect(Hotkey(keyCode: Keys.keypadSlash, modifiers: .command) == nil, "テンキーの「/」は、文字の「/」とは別のキー")
}

@Test func 色を書き出して読み戻せる() {
    for hex in ["#1C1C1E", "#FFD54A", "#000000", "#FFFFFF"] { #expect(RGB(hex: hex)?.hex == hex) }
    #expect(RGB(red: 1.2, green: -0.1, blue: 0.5).hex == "#FF0080")
}

@Test func ラベルの文字のうち起動キーでないものをCommandクリックに使う() {
    let f: UInt16 = 3, j: UInt16 = 38
    var config = Config()
    config.labelCharacters = "fj"
    #expect(config.commandClickKeys == [f, j])
    config.hotkey = "cmd+j"
    #expect(config.commandClickKeys == [f])
    config.hotkey = "shift+cmd+j"
    #expect(config.commandClickKeys == [f, j])
}
