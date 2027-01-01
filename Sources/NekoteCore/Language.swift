import Foundation

/// 画面に出す言葉。OS で使いたい順に並べてある言語のうち、最初の、対応している言語。どちらもなければ英語。
public enum Language {
    case english, japanese

    public static let current = first(of: Locale.preferredLanguages)

    static func first(of codes: [String]) -> Language {
        for code in codes {
            switch Locale.Language(identifier: code).languageCode {
            case .japanese: return .japanese
            case .english: return .english
            default: continue
            }
        }
        return .english
    }

    public static func text(_ english: String, _ japanese: String) -> String {
        current == .japanese ? japanese : english
    }
}
