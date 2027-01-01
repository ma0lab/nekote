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
