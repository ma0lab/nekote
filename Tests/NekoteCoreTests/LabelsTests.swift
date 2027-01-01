import Testing
@testable import NekoteCore

private let home = Array("ASDFGHJKL")

@Test func 文字数までは1文字で割り当てる() {
    #expect(Labels.make(count: 3, characters: home) == ["A", "S", "D"])
    #expect(Labels.make(count: 9, characters: home).allSatisfy { $0.count == 1 })
    #expect(Labels.make(count: 0, characters: home).isEmpty)
}

@Test func 足りなければ後ろの文字から伸ばす() {
    let labels = Labels.make(count: 10, characters: home)
    #expect(labels == ["A", "S", "D", "F", "G", "H", "J", "K", "LA", "LS"])
}

@Test(arguments: [1, 2, 9, 10, 17, 81, 82, 500, 1500])
func 重複も先頭の一致もない(count: Int) {
    let labels = Labels.make(count: count, characters: home)
    #expect(labels.count == count)
    let sorted = labels.sorted()
    for (a, b) in zip(sorted, sorted.dropFirst()) { #expect(!b.hasPrefix(a)) }
}

@Test func 二文字で足りる数は二文字までに収まる() {
    #expect(Labels.make(count: 81, characters: home).map(\.count).max() == 2)
    #expect(Labels.make(count: 20, characters: Array("AB")).count == 20)
}

@Test func 打つと絞り込まれて決まる() {
    var input = LabelInput(labels: ["A", "LA", "LS"])
    #expect(input.type("X") == .ignored)
    #expect(input.type("L") == .narrowed)
    #expect(input.type("L") == .ignored)
    #expect(input.typed == "L")
    #expect(input.type("S") == .matched(2))
}

@Test func 一文字戻せる() {
    var input = LabelInput(labels: ["A", "LA"])
    _ = input.type("L")
    input.deleteLast()
    input.deleteLast()
    #expect(input.type("A") == .matched(0))
}
