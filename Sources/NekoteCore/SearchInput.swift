/// パレットで探すものの種類。並びは、一覧に出す順。
public enum SearchSource: CaseIterable {
    /// 画面に見えている部品
    case targets
    case apps
    /// 前面のアプリのメニューにある操作
    case commands
}

/// パレットに打った文字と、当てはまるもの。
public struct SearchInput {
    public struct Match: Equatable {
        public let source: SearchSource
        /// その種類の中での番号
        public let index: Int
    }

    /// 一覧に出す、1つの種類の分
    public struct Section: Equatable {
        public let source: SearchSource
        /// 当てはまる数。limit までしか出さないので、rows より多いことがある。
        public let count: Int
        /// 出すもの。matches の中での番号。
        public let rows: Range<Int>
    }

    /// 読み終わった種類だけが入る
    private var names: [SearchSource: NameSearch] = [:]
    public private(set) var typed = ""
    /// 当てはまるもの。種類の順。
    public private(set) var matches: [Match] = []
    /// matches のうち、return で選ぶもの
    public private(set) var selected = 0

    public init() {}

    /// return で選ぶもの
    public var target: Match? { matches.indices.contains(selected) ? matches[selected] : nil }

    /// 全部の種類を読み終わった
    public var isReady: Bool { names.count == SearchSource.allCases.count }

    /// まだ読んでいない種類があっても、return で選ぶものが、もう変わらない
    public var isTargetFixed: Bool { isReady || isFixed(selected) }

    /// まだ読んでいない種類があっても、step だけ移った先が、もう変わらない
    public func canMove(by step: Int) -> Bool { isReady || (isFixed(selected) && isFixed(selected + step)) }

    private func isFixed(_ index: Int) -> Bool {
        guard matches.indices.contains(index) else { return false }
        return SearchSource.allCases.prefix { $0 != matches[index].source }.allSatisfy { names[$0] != nil }
    }

    public mutating func add(_ found: NameSearch, for source: SearchSource) {
        names[source] = found
        find()
        if !matches.indices.contains(selected) { selected = 0 }
    }

    public mutating func type(_ character: Character) {
        typed += character.lowercased()
        find()
        selected = 0
    }

    public mutating func deleteLast() {
        _ = typed.popLast()
        find()
        selected = 0
    }

    /// step が 1 なら次、-1 なら前に移る。端まで行くと、反対の端に移る。
    public mutating func move(by step: Int) {
        if !matches.isEmpty { selected = (selected + step + matches.count) % matches.count }
    }

    /// 一覧に出ている行のうち、上から9つまで。matches の中での番号で、並びの順に、数字の1から付ける。
    /// 先に並ぶ種類をまだ読んでいなければ、数字が変わるので入れない。
    public func numbered(limit: Int) -> [Int] {
        sections(limit: limit).flatMap(\.rows).prefix(9).filter(isFixed)
    }

    /// 種類ごとに limit 個までを出す。選んでいるものが入るように、出す所をずらす。
    public func sections(limit: Int) -> [Section] {
        SearchSource.allCases.compactMap { source in
            guard let first = matches.firstIndex(where: { $0.source == source }) else { return nil }
            let count = matches[first...].prefix { $0.source == source }.count
            let hidden = (first..<first + count).contains(selected) ? max(0, selected - first - limit + 1) : 0
            let start = first + hidden
            return Section(source: source, count: count, rows: start..<start + min(limit, count))
        }
    }

    private mutating func find() {
        matches = SearchSource.allCases.flatMap { source in
            (names[source]?.matches(typed) ?? []).map { Match(source: source, index: $0) }
        }
    }
}
