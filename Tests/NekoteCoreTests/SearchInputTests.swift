import Testing
@testable import NekoteCore

private func names(_ names: [String]) -> NameSearch { NameSearch(names: names.map { [$0] }) }
private let targets = names(["Save", "Open", "Save As", "Send"]), apps = names(["Notes", "Safari"])
private let commands = names(["Select All", "Paste"])

private func match(_ source: SearchSource, _ index: Int) -> SearchInput.Match { .init(source: source, index: index) }

private func input(_ typed: String) -> SearchInput {
    var input = SearchInput()
    input.add(targets, for: .targets)
    input.add(apps, for: .apps)
    input.add(commands, for: .commands)
    for character in typed { input.type(character) }
    return input
}

@Test func 当てはまるものを種類の順に並べる() {
    #expect(input("sa").matches == [match(.targets, 0), match(.targets, 2), match(.apps, 1)])
    #expect(input("SE").matches == [match(.targets, 3), match(.commands, 0)])
    #expect(input("note").matches == [match(.apps, 0)])
    #expect(input("").matches.isEmpty)
}

@Test func 名前があとから届いても打った文字で探す() {
    var input = SearchInput()
    for character in "SA" { input.type(character) }
    #expect(input.typed == "sa")
    #expect(input.target == nil)
    input.add(apps, for: .apps)
    #expect(input.target == match(.apps, 1))
    input.add(targets, for: .targets)
    #expect(input.target == match(.targets, 0))
}

@Test func 先に並ぶ種類を読み終わるまでは選ぶものが決まらない() {
    var input = SearchInput()
    input.type("s")
    #expect(!input.isTargetFixed)
    input.add(apps, for: .apps)
    #expect(!input.isTargetFixed, "部品が、アプリより前に入るかもしれない")
    input.add(names(["Open"]), for: .targets)
    #expect(input.target == match(.apps, 1))
    #expect(input.isTargetFixed && !input.isReady, "操作は、アプリより後ろにしか入らない")
    input.type("z")
    #expect(!input.isTargetFixed, "操作で見つかるかもしれない")
    input.add(commands, for: .commands)
    #expect(input.isTargetFixed && input.isReady)
}

@Test func 次と前の候補に移ると端から反対の端に移る() {
    var input = input("sa")
    for index in [1, 2, 0] {
        input.move(by: 1)
        #expect(input.selected == index)
    }
    for index in [2, 1, 0] {
        input.move(by: -1)
        #expect(input.selected == index)
    }
}

@Test func 打つか消すと選択は先頭に戻る() {
    var input = input("s")
    input.move(by: 1)
    input.type("a")
    #expect(input.selected == 0)
    input.move(by: 1)
    #expect(input.target == match(.targets, 2))
    input.deleteLast()
    #expect(input.selected == 0)
    #expect(input.matches.count == 5)
}

@Test func 何も打っていないときに消しても移っても何も起きない() {
    var input = input("")
    input.deleteLast()
    input.move(by: 1)
    input.move(by: -1)
    #expect(input.typed.isEmpty)
    #expect(input.target == nil)
    #expect(input.sections(limit: 4).isEmpty)
}

@Test func 一覧には種類ごとに決まった数までを選んだものが入るように出す() {
    var input = SearchInput()
    input.add(names((1...6).map { "Item \($0)" }), for: .targets)
    input.add(names([]), for: .apps)
    input.add(names(["Item A", "Item B"]), for: .commands)
    for character in "item" { input.type(character) }
    func rows() -> [Range<Int>] { input.sections(limit: 4).map(\.rows) }

    #expect(input.sections(limit: 4) == [
        .init(source: .targets, count: 6, rows: 0..<4), .init(source: .commands, count: 2, rows: 6..<8),
    ])
    for _ in 0..<3 { input.move(by: 1) }
    #expect(rows() == [0..<4, 6..<8])
    input.move(by: 1)
    #expect(rows() == [1..<5, 6..<8])
    input.move(by: 1)
    #expect(rows() == [2..<6, 6..<8])
    input.move(by: 1)
    #expect(rows() == [0..<4, 6..<8], "ほかの種類に移ると、先頭に戻る")
}

@Test func 部品だけ読んだ状態でも部品の中では移れてあとから足しても選択が変わらない() {
    var input = SearchInput()
    for character in "sa" { input.type(character) }
    #expect(!input.canMove(by: 1))
    input.add(targets, for: .targets)
    #expect(input.canMove(by: 1))
    #expect(!input.canMove(by: -1), "端から移る先は、まだ決まらない")
    input.move(by: 1)
    #expect(input.target == match(.targets, 2))
    #expect(input.canMove(by: -1))
    #expect(!input.canMove(by: 1), "次に、アプリが入るかもしれない")
    input.add(apps, for: .apps)
    #expect(input.target == match(.targets, 2))
    #expect(input.canMove(by: 1))
    input.add(commands, for: .commands)
    #expect(input.target == match(.targets, 2))
    #expect(input.canMove(by: 1) && input.canMove(by: -1))
}

@Test func 先に並ぶ種類を読み終わるまでは移れない() {
    var input = SearchInput()
    input.add(targets, for: .targets)
    input.add(commands, for: .commands)
    for character in "se" { input.type(character) }
    #expect(input.matches == [match(.targets, 3), match(.commands, 0)])
    #expect(!input.canMove(by: 1), "アプリが、間に入るかもしれない")
}

@Test func 出ている行に上から九つまで数字を付ける() {
    var input = SearchInput()
    input.add(names((1...6).map { "Item \($0)" }), for: .targets)
    input.add(names((1...3).map { "Item \($0)" }), for: .apps)
    input.add(names((1...4).map { "Item \($0)" }), for: .commands)
    #expect(input.numbered(limit: 4).isEmpty)
    for character in "item" { input.type(character) }
    #expect(input.numbered(limit: 4) == [0, 1, 2, 3, 6, 7, 8, 9, 10])
    for _ in 0..<5 { input.move(by: 1) }
    #expect(input.numbered(limit: 4) == [2, 3, 4, 5, 6, 7, 8, 9, 10], "出す所がずれたら、出ている行に付け直す")
}

@Test func 先に並ぶ種類を読み終わった行にだけ数字を付ける() {
    var input = SearchInput()
    input.type("s")
    input.add(apps, for: .apps)
    #expect(input.numbered(limit: 4).isEmpty)
    input.add(targets, for: .targets)
    #expect(input.numbered(limit: 4) == [0, 1, 2, 3])
    input.add(commands, for: .commands)
    #expect(input.numbered(limit: 4) == [0, 1, 2, 3, 4])
}
