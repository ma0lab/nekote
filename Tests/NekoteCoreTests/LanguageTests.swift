import Testing
@testable import NekoteCore

@Test func 対応している言語を使いたい順に選ぶ() {
    #expect(Language.first(of: ["ja-JP", "en-US"]) == .japanese)
    #expect(Language.first(of: ["en-GB", "ja-JP"]) == .english)
    #expect(Language.first(of: ["fr-FR", "ja"]) == .japanese)
    #expect(Language.first(of: ["fr-FR"]) == .english)
    #expect(Language.first(of: []) == .english)
}
