import Foundation

/// 部品の名前を、打った英字で探す。日本語の名前は、読みのローマ字でも見つかる。
public struct NameSearch {
    private let names: [[SearchName]]

    /// names は、部品ごとの名前。1つの部品に、いくつあってもよい。一番の名前を先に置く。
    public init(names: [[String]]) {
        var prepared = [[SearchName]](repeating: [], count: names.count)
        prepared.withUnsafeMutableBufferPointer { buffer in
            // それぞれが自分の番号の所だけに書くので、同時に動いてもぶつからない
            let buffer = buffer
            DispatchQueue.concurrentPerform(iterations: names.count) { buffer[$0] = names[$0].map(SearchName.init) }
        }
        self.names = prepared
    }

    /// 当てはまる部品の番号。一番の名前で合うもの、ほかの名前（ファイルの種類など）で合うもの、の順。
    /// それぞれ、名前の頭から合うものを、途中の言葉の頭から合うものより先にする。
    /// どれもないときだけ、言葉の途中で合うものを返す。
    public func matches(_ typed: String) -> [Int] {
        let typed = SearchName.Query(typed)
        guard !typed.isEmpty else { return [] }
        var found = heads(plain: typed.plain, reading: typed.reading)
        for reading in typed.unfinished {
            let known = Set(found)
            found += heads(plain: nil, reading: reading).filter { !known.contains($0) }
        }
        return found.isEmpty ? names.indices.filter { names[$0].contains { $0.contains(typed) } } : found
    }

    /// 言葉の頭から合うもの。
    private func heads(plain: String?, reading: String) -> [Int] {
        var heads: [[Int]] = [[], [], [], []]
        for (index, names) in names.enumerated() {
            let places = names.map { $0.place(plain: plain, reading: reading) }
            guard let first = places.firstIndex(where: { $0 != nil }) else { continue }
            let isStart = first == 0 ? places[0] == .start : places.contains(.start)
            heads[(first == 0 ? 0 : 2) + (isStart ? 0 : 1)].append(index)
        }
        return heads.flatMap { $0 }
    }
}

struct SearchName {
    /// 打った文字と合う言葉が、名前の頭か、途中か
    enum Place { case start, word }

    struct Query {
        let plain: String
        let reading: String
        /// 末尾の子音が書きかけのときに、ありうる読み
        let unfinished: [String]
        var isEmpty: Bool { plain.isEmpty }

        init(_ text: String) {
            plain = Romaji.plain(text)
            reading = Romaji.joined([Romaji.unified(plain)])
            unfinished = Romaji.unfinished(reading)
        }
    }

    /// それぞれの言葉から、名前の終わりまで。英語の名前を、つづりのまま探すため。
    private let plain: [String]
    /// 同じものを、ローマ字の書き方をそろえた形で
    private let reading: [String]
    /// reading のうち、先頭から続く英単語の長さ。読みがここまでしか合わなければ、see で Search が見つかるような、つづりの違う一致になる。
    private let spelled: [Int]

    init(_ name: String) {
        let words = Romaji.words(in: name)
        // 置き換えは遅いので、言葉ごとではなく、名前ごとに1回で済ませる
        let unified = Romaji.unified(words.map(\.text).joined(separator: " ")).split(separator: " ").map(String.init)
        plain = words.indices.map { words[$0...].map(\.text).joined() }
        reading = words.indices.map { Romaji.joined(unified[$0...]) }
        spelled = words.indices.map { start in
            Romaji.joined(zip(words[start...], unified[start...]).prefix { $0.0.isSpelled }.map(\.1)).count
        }
    }

    /// plain が nil なら、読みだけを比べる。
    func place(plain typed: String?, reading typedReading: String) -> Place? {
        let first = plain.indices.first {
            typed.map(plain[$0].hasPrefix) == true
                || typedReading.count > spelled[$0] && reading[$0].hasPrefix(typedReading)
        }
        return first.map { $0 == 0 ? .start : .word }
    }

    /// 言葉の途中も含めて、どこかで合う。
    func contains(_ typed: Query) -> Bool {
        guard !plain.isEmpty else { return false }
        return plain[0].contains(typed.plain) || spelled[0] < reading[0].count && reading[0].contains(typed.reading)
    }
}

enum Romaji {
    /// 読み間違えやすい言葉
    private static let corrections = [("お気に入り", "おきにいり"), ("日本", "にほん"), ("既読", "きどく")]

    /// ローマ字の書き方の違い。前から順に置き換える。
    private static let spellings = [
        ("sy", "sh"), ("si", "shi"), ("thi", "ti"), ("ty", "ch"), ("cy", "ch"), ("ti", "chi"), ("cch", "tch"), ("tu", "tsu"),
        ("zy", "j"), ("jy", "j"), ("zi", "ji"), ("dj", "j"), ("dhi", "di"), ("di", "ji"), ("dzu", "zu"), ("du", "zu"),
        ("wi", "ui"), ("we", "ue"),
    ]

    /// 書きかけの子音と、書き終わったあとにそろえた形でありうる子音。長いものを先に置く。
    private static let endings: [(typed: String, unified: [String])] = [
        ("sh", []), ("ch", []), ("tt", ["tch"]), ("cc", ["tc"]), ("th", ["ch"]), ("dh", ["j"]),
        ("t", ["ch"]), ("c", ["tc"]), ("z", ["j"]), ("d", ["j", "z"]), ("h", ["f"]), ("w", ["u"]),
    ]

    /// 名前を言葉に分けて、日本語は読みのローマ字にする。isSpelled は、つづりのままの英単語。
    static func words(in name: String) -> [(text: String, isSpelled: Bool)] {
        let name = corrections.reduce(name) { $0.replacingOccurrences(of: $1.0, with: $1.1) } as NSString
        let tokenizer = CFStringTokenizerCreate(
            nil, name, CFRange(location: 0, length: name.length), kCFStringTokenizerUnitWord,
            Locale(identifier: "ja") as CFLocale)
        var words: [(text: String, isSpelled: Bool)] = []
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            let word = name.substring(with: NSRange(location: range.location, length: range.length))
            // 日本語の文の中では、英単語の読みもカタカナ読みになる
            if folded(word).allSatisfy(\.isASCII) {
                words.append((plain(word), true))
                continue
            }
            let latin = CFStringTokenizerCopyCurrentTokenAttribute(tokenizer, kCFStringTokenizerAttributeLatinTranscription)
            // 「ヴァ」は vu~a、「ウィ」は u~i のように返る
            words.append((plain((latin as? String ?? word).replacingOccurrences(of: "vu~", with: "v")), false))
        }
        return words.filter { !$0.text.isEmpty }
    }

    /// 英字と数字だけの、小文字にする。
    static func plain(_ text: String) -> String {
        folded(text).filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
    }

    /// 末尾の書きかけの子音を、ありうる子音に置き換える。
    static func unfinished(_ reading: String) -> [String] {
        guard let ending = endings.first(where: { reading.hasSuffix($0.typed) }) else { return [] }
        return ending.unified.map { reading.dropLast(ending.typed.count) + $0 }
    }

    /// si と shi のような、書き方の違いをそろえる。
    static func unified(_ word: String) -> String {
        var word = spellings.reduce(word) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
        // shu や chu は、そのまま
        word = word.replacingOccurrences(of: "(?<![sc])hu", with: "fu", options: .regularExpression)
        return word
    }

    /// つなげて、長い音と「ん」を1文字にする。「ー」を打っても打たなくても、「きょう」を kyo と打っても見つかる。
    static func joined(_ words: some Sequence<String>) -> String {
        var result = ""
        var last: Character?
        for character in words.joined() {
            let isLong = last == character && "aiueon".contains(character) || last == "o" && character == "u"
            if isLong { continue }
            result.append(character)
            last = character
        }
        return result
    }
}
