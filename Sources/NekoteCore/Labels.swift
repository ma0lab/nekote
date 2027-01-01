/// 部品に割り当てるラベルを作る。
public enum Labels {
    /// どのラベルも、ほかのラベルの先頭にならない（打ち終わりが一意に決まる）。
    /// 足りないときは、並びの後ろの文字から2文字に伸ばすので、前の文字ほど短いまま残る。
    public static func make(count: Int, characters: [Character]) -> [String] {
        guard count > 0, characters.count > 1 else { return [] }
        var levels: [[String]] = [characters.map(String.init)]
        var total = characters.count
        while total < count {
            // 一番短い段の、最後のラベルを1つ伸ばす
            let depth = levels.firstIndex { !$0.isEmpty }!
            let parent = levels[depth].removeLast()
            if levels.count == depth + 1 { levels.append([]) }
            levels[depth + 1].insert(contentsOf: characters.map { parent + String($0) }, at: 0)
            total += characters.count - 1
        }
        return Array(levels.joined().prefix(count))
    }
}

/// 打った文字で、ラベルを絞り込む。
public struct LabelInput {
    public enum Result: Equatable {
        case narrowed
        case matched(Int)
        case ignored
    }

    public let labels: [String]
    public private(set) var typed = ""

    public init(labels: [String]) {
        self.labels = labels
    }

    public mutating func type(_ character: Character) -> Result {
        let next = typed + String(character)
        if let index = labels.firstIndex(of: next) {
            typed = next
            return .matched(index)
        }
        guard labels.contains(where: { $0.hasPrefix(next) }) else { return .ignored }
        typed = next
        return .narrowed
    }

    public mutating func deleteLast() {
        if !typed.isEmpty { typed.removeLast() }
    }
}
