/// ラベルに使う文字の組。並びの前の文字ほど、短いラベルに使われる。
public enum LabelPreset: CaseIterable {
    /// 中段に、中指の上（E・I）と人差し指の下（V・M）を足したもの。打ちやすい順。
    case recommended
    case homeRow
    case custom

    public var characters: String? {
        switch self {
        case .recommended: "FJDKSLAVMEIGH"
        case .homeRow: "FJDKSLAGH"
        case .custom: nil
        }
    }
}

extension Config {
    public var preset: LabelPreset {
        LabelPreset.allCases.first { $0.characters == labelCharacters.uppercased() } ?? .custom
    }

    /// ラベルに使える文字の組か。重複のない英数字が2文字以上いる。
    public static func isValid(labelCharacters: String) -> Bool {
        let characters = Array(labelCharacters.uppercased())
        return characters.count > 1 && Set(characters).count == characters.count
            && characters.allSatisfy { Keys.letters[$0] != nil }
    }
}
