/// 名前で探すときに打った文字と、当てはまる部品。
public struct SearchInput {
    /// 名前を読み終わるまでは nil
    public var names: NameSearch? { didSet { find() } }
    public private(set) var typed = ""
    /// 当てはまる部品の番号
    public private(set) var matches: [Int] = []
    /// matches のうち、return で押すもの
    public private(set) var selected = 0

    public init() {}

    /// return で押す部品の番号
    public var target: Int? { matches.indices.contains(selected) ? matches[selected] : nil }

    public mutating func type(_ character: Character) {
        typed += character.lowercased()
        find()
    }

    public mutating func deleteLast() {
        _ = typed.popLast()
        find()
    }

    public mutating func selectNext() {
        if !matches.isEmpty { selected = (selected + 1) % matches.count }
    }

    private mutating func find() {
        matches = names?.matches(typed) ?? []
        selected = 0
    }
}
