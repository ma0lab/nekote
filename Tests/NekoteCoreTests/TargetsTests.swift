import CoreGraphics
import Testing
@testable import NekoteCore

private func box(_ width: CGFloat, _ height: CGFloat) -> CGRect { CGRect(x: 0, y: 0, width: width, height: height) }

@Test func ボタンを囲む枠は外す() {
    #expect(Targets.select([
        Candidate(kind: .group, frame: box(1000, 700)),
        Candidate(kind: .group, frame: box(28, 28), parent: 0),
        Candidate(kind: .control, frame: box(28, 28), parent: 1),
    ]) == [2])
}

@Test func 中に押せるものがない小さな枠は残す() {
    #expect(Targets.select([
        Candidate(kind: .group, frame: box(1000, 700)),
        Candidate(kind: .group, frame: box(120, 32), parent: 0),
        Candidate(kind: .group, frame: box(600, 240), parent: 0),
        Candidate(kind: .group, frame: box(200, 200), parent: 0),
        // 大きな枠が、スクロールで一部だけ見えている
        Candidate(kind: .group, frame: box(600, 50), size: CGSize(width: 600, height: 240), parent: 0),
    ]) == [1, 3])
}

@Test func キーボードで選べるカードは中にボタンがあっても残す() {
    #expect(Targets.select([
        Candidate(kind: .group, frame: box(700, 640), isFocusable: true),
        Candidate(kind: .group, frame: box(300, 200), parent: 0, isFocusable: true),
        Candidate(kind: .control, frame: box(24, 24), parent: 1),
    ]) == [1, 2])
}

@Test func ボタンの中の文字や絵は外す() {
    #expect(Targets.select([
        Candidate(kind: .control, frame: box(200, 32)),
        Candidate(kind: .content, frame: box(20, 20), parent: 0),
        Candidate(kind: .group, frame: box(80, 20), parent: 0),
        Candidate(kind: .content, frame: box(20, 20)),
    ]) == [0, 3])
}

@Test func 使えないボタンとそれを囲む枠は外す() {
    #expect(Targets.select([
        Candidate(kind: .group, frame: box(28, 28)),
        Candidate(kind: .control, frame: box(28, 28), parent: 0, isUsable: false),
    ]).isEmpty)
}

@Test func 使えない文字や絵だけを囲む枠は残す() {
    #expect(Targets.select([
        Candidate(kind: .group, frame: box(28, 28)),
        Candidate(kind: .content, frame: box(20, 20), parent: 0, isUsable: false),
    ]) == [0])
}

@Test func 見えないスイッチを囲む枠は残す() {
    // 読み上げ用の、1pxのスイッチ
    #expect(Targets.select([
        Candidate(kind: .group, frame: box(44, 24)),
        Candidate(kind: .setting, frame: box(1, 1), parent: 0, isUsable: false),
    ]) == [0])
    // スクロールで完全に隠れたスイッチ
    #expect(Targets.select([
        Candidate(kind: .group, frame: box(200, 100), size: CGSize(width: 200, height: 200)),
        Candidate(kind: .setting, frame: .null, size: CGSize(width: 36, height: 16), parent: 0, isUsable: false),
    ]) == [0])
}

@Test func スイッチが隠れた設定の行は外す() {
    #expect(Targets.select([
        Candidate(kind: .row, frame: box(468, 13), size: CGSize(width: 468, height: 40), childCount: 1),
        Candidate(kind: .setting, frame: box(36, 1), size: CGSize(width: 36, height: 16), parent: 0, isUsable: false),
    ]).isEmpty)
}

@Test func 設定の行は中のスイッチだけを残す() {
    #expect(Targets.select([
        Candidate(kind: .row, frame: box(468, 40), childCount: 1),
        Candidate(kind: .setting, frame: box(36, 16), parent: 0),
        Candidate(kind: .row, frame: box(232, 32), childCount: 1),
        Candidate(kind: .control, frame: box(100, 24), parent: 2),
    ]) == [1, 3])
}

@Test func 選ぶための行は中に小さなボタンがあっても残す() {
    #expect(Targets.select([
        // メールの一覧のように、小さなボタンがある行
        Candidate(kind: .row, frame: box(300, 70), childCount: 1),
        Candidate(kind: .control, frame: box(16, 16), parent: 0),
        // Finder のように、開けるセルがある行
        Candidate(kind: .row, frame: box(147, 20), childCount: 1),
        Candidate(kind: .cell, frame: box(127, 20), parent: 2),
        Candidate(kind: .control, frame: box(15, 14), parent: 3),
        // 列がいくつもある表の行
        Candidate(kind: .row, frame: box(700, 24), childCount: 4),
        Candidate(kind: .setting, frame: box(80, 20), parent: 5),
        // 開閉の三角がある、フォルダの行
        Candidate(kind: .row, frame: box(300, 20), childCount: 1),
        Candidate(kind: .control, frame: box(14, 22), parent: 7),
    ]) == [0, 1, 2, 4, 5, 6, 7, 8])
}

@Test func 右端のボタンは行の代わりにしない() {
    #expect(Targets.select([
        Candidate(kind: .row, frame: box(300, 32), childCount: 1),
        Candidate(kind: .control, frame: CGRect(x: 240, y: 4, width: 50, height: 24), parent: 0),
    ]) == [0, 1])
}

@Test func カレンダーは日付のセルを残して行を外す() {
    #expect(Targets.select([
        Candidate(kind: .row, frame: box(280, 40), childCount: 7),
        Candidate(kind: .cell, frame: box(40, 40), parent: 0),
        Candidate(kind: .cell, frame: box(40, 40), parent: 0),
    ]) == [1, 2])
}

@Test func 行の外にあるセルは枠と同じように見分ける() {
    #expect(Targets.select([
        Candidate(kind: .cell, frame: box(200, 200)),
        Candidate(kind: .cell, frame: box(200, 200)),
        Candidate(kind: .control, frame: box(24, 24), parent: 1),
        Candidate(kind: .cell, frame: box(200, 200), isFocusable: true),
        Candidate(kind: .control, frame: box(24, 24), parent: 3),
    ]) == [0, 2, 3, 4])
}

@Test func 入力欄の中の候補は残す() {
    #expect(Targets.select([
        Candidate(kind: .input, frame: box(300, 200)),
        Candidate(kind: .content, frame: box(300, 30), parent: 0),
        Candidate(kind: .content, frame: box(300, 30), parent: 0),
    ]) == [0, 1, 2])
}

@Test func 端しか見えない部品を見分ける() {
    func isHidden(_ frame: CGRect, _ shown: CGRect, _ kind: Candidate.Kind = .control) -> Bool {
        Targets.isMostlyHidden(frame, shown: shown, kind: kind)
    }
    #expect(isHidden(box(271, 32), box(271, 5)))
    #expect(isHidden(box(271, 5), box(271, 5)))
    #expect(isHidden(box(6, 30), box(6, 20)))
    #expect(isHidden(box(468, 40), box(468, 11)))
    #expect(isHidden(box(100, 30), box(10, 30)))
    #expect(!isHidden(box(9, 9), box(9, 9)))
    // 1文字のリンク
    #expect(!isHidden(box(7.79, 16), box(7.79, 16)))
    #expect(!isHidden(box(7.79, 16), box(7.79, 15)))
    #expect(isHidden(box(7.79, 16), box(7.79, 7)))
    #expect(!isHidden(box(600, 5000), box(600, 700)))
    // 細いスライダー
    #expect(!isHidden(box(400, 4), box(400, 4), .setting))
    #expect(!isHidden(box(400, 4), box(300, 4), .setting))
    #expect(isHidden(box(400, 20), box(400, 4), .setting))
    let slider = CGRect(x: 0.1, y: 1 / 3.0, width: 400.1, height: 4.1)
    #expect(!isHidden(slider, slider.intersection(CGRect(x: -7.7, y: -3.3, width: 900, height: 900)), .setting))
}
