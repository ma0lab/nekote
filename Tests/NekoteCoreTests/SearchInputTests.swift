import Testing
@testable import NekoteCore

private let names = NameSearch(names: [["Save"], ["Open"], ["Save As"], ["Send"]])

private func input(_ typed: String, names: NameSearch? = names) -> SearchInput {
    var input = SearchInput()
    input.names = names
    for character in typed { input.type(character) }
    return input
}

@Test func 名前があとから届いても打った文字で探す() {
    var input = input("SA", names: nil)
    #expect(input.typed == "sa")
    #expect(input.matches.isEmpty)
    #expect(input.target == nil)
    input.names = names
    #expect(input.matches == [0, 2])
    #expect(input.target == 0)
}

@Test func 次の候補に移ると最後から先頭に戻る() {
    var input = input("s")
    #expect(input.target == 0)
    for target in [2, 3, 0] {
        input.selectNext()
        #expect(input.target == target)
    }
}

@Test func 打つか消すと選択は先頭に戻る() {
    var input = input("s")
    input.selectNext()
    input.type("a")
    #expect(input.selected == 0)
    input.selectNext()
    #expect(input.target == 2)
    input.deleteLast()
    #expect(input.selected == 0)
    #expect(input.matches == [0, 2, 3])
}

@Test func 何も打っていないときに消しても移っても何も起きない() {
    var input = input("")
    input.deleteLast()
    input.selectNext()
    #expect(input.typed.isEmpty)
    #expect(input.target == nil)
}
