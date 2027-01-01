import Testing
@testable import NekoteCore

private func finds(_ name: String, _ typed: String) -> Bool { NameSearch(names: [[name]]).matches(typed) == [0] }

@Test(arguments: [
    ("保存", "hozon"), ("設定", "settei"), ("ダウンロード", "daun"), ("ダウンロード", "daunro-do"), ("ダウンロード", "daunrodo"),
    ("共有", "kyouyuu"), ("共有", "kyoyu"), ("メール", "me-ru"), ("フォルダ", "foruda"), ("ウェブ", "webu"), ("ウィンドウ", "windou"),
    ("ヴォイス", "voisu"), ("パーティー", "pa-thi-"), ("翻訳", "honnyaku"), ("翻訳", "honyaku"), ("最近の項目", "saikinnnokoumoku"),
    ("お気に入り", "okiniiri"), ("日本語", "nihongo"), ("既読", "kidoku"),
])
func 日本語の名前を読みで探せる(name: String, typed: String) {
    #expect(finds(name, typed))
}

@Test(arguments: [
    ("新規", "sinki"), ("新規", "shinki"), ("通知", "tuuti"), ("通知", "tsuuchi"), ("書類", "syorui"), ("表示", "hyouzi"),
    ("再生", "saisei"), ("フィルタ", "firuta"), ("日付", "hiduke"), ("日付", "hizuke"), ("マッチ", "matti"), ("マッチ", "macchi"),
    ("チャット", "tyatto"), ("チャット", "chatto"), ("じゃんけん", "zyannkenn"), ("じゃんけん", "jyanken"), ("分類", "bunnrui"),
    ("複製", "hukusei"), ("複製", "fukusei"), ("出力", "syuturyoku"), ("注文", "tyuumonn"), ("縮む", "chidimu"), ("縮む", "chijimu"),
])
func ローマ字の書き方が違っても探せる(name: String, typed: String) {
    #expect(finds(name, typed))
}

@Test(arguments: ["保存", "通知", "出力", "注文", "新規作成", "ダウンロード", "書類"])
func 打っている途中でも当てはまり続ける(name: String) {
    let whole = ["保存": "hozon", "通知": "tsuuchi", "出力": "shutsuryoku", "注文": "chuumon", "新規作成": "shinkisakusei",
                 "ダウンロード": "daunrodo", "書類": "shorui"][name]!
    for length in 1...whole.count { #expect(finds(name, String(whole.prefix(length))), "\(whole.prefix(length))") }
}

@Test(arguments: [
    ("New Tab", "new tab"), ("New Tab", "newtab"), ("New Tab", "tab"), ("Title", "t"), ("Title", "title"), ("Système", "systeme"),
    ("README.md", "readme.md"), ("3件の通知", "3ken"), ("ＡＢＣ", "abc"), ("Sign in", "si"), ("Huge", "hu"),
])
func 英語の名前はつづりで探せる(name: String, typed: String) {
    #expect(finds(name, typed))
}

@Test func 名前の頭から合うものを先にする() {
    let search = NameSearch(names: [["新しいダウンロード"], ["ダウンロード"], ["設定"], ["ダウンロード済み"]])
    #expect(search.matches("daun") == [1, 3, 0])
}

@Test func 言葉の途中で合うものは頭から合うものがないときだけ返す() {
    let search = NameSearch(names: [["Reload"], ["Load"]])
    #expect(search.matches("load") == [1])
    #expect(search.matches("eload") == [0])
    #expect(search.matches("zzz") == [])
}

@Test func 一つの部品の名前のどれでも見つかる() {
    let search = NameSearch(names: [[], ["four.txt", "標準テキスト書類"], [""]])
    #expect(search.matches("four") == [1])
    #expect(search.matches("hyoujun") == [1])
}

@Test(arguments: ["", " ", "/", "-"])
func 何も打っていなければ何も返さない(typed: String) {
    #expect(NameSearch(names: [["保存"], [""]]).matches(typed) == [])
}

@Test func 一番の名前で合うものをほかの名前で合うものより先にする() {
    let search = NameSearch(names: [["a.txt", "書類"], ["新しい書類"], ["書類"]])
    #expect(search.matches("shorui") == [2, 1, 0])
}

@Test(arguments: [
    ("通知", "tuuti"), ("表示", "hyouzi"), ("閉じる", "toziru"), ("複製", "hukusei"), ("マッチ", "matti"), ("マッチ", "macchi"),
    ("チャット", "tyatto"), ("出力", "syuturyoku"), ("続く", "tuduku"), ("ウェブ", "webu"), ("パーティー", "pa-thi-"), ("自動", "zidou"),
    ("縮む", "tidimu"), ("一致", "itti"),
])
func 訓令式で打っている途中でも当てはまり続ける(name: String, typed: String) {
    for length in 1...typed.count { #expect(finds(name, String(typed.prefix(length))), "\(typed.prefix(length))") }
}

@Test(arguments: [
    ("Googleで検索", "google"), ("Googleで検索", "googledekensaku"), ("Googleで検索", "kensaku"), ("URLをコピー", "url"),
    ("URLをコピー", "kopi"), ("PDFとして書き出す", "pdf"), ("PDFとして書き出す", "kakidasu"), ("iCloud Drive", "icloud"),
    ("iCloud Drive", "drive"), ("Title を閉じる", "titlewotoz"), ("Title を閉じる", "titlewotoziru"),
])
func 日本語に混ざった英単語はつづりで探せる(name: String, typed: String) {
    #expect(finds(name, typed))
}

@Test(arguments: [("see", ["Search", "See all"]), ("too", ["Top", "Tools"]), ("si", ["Ship", "Sign in"])])
func 英単語はつづりが違えば読みが同じでも選ばない(typed: String, names: [String]) {
    #expect(NameSearch(names: names.map { [$0] }).matches(typed) == [1])
}

@Test func 書きかけの子音で合うものは打ったとおりに合うもののあとにする() {
    #expect(NameSearch(names: [["チャット"], ["Top"], ["追加"]]).matches("t") == [1, 2, 0])
}

@Test func 部品が多くても番号はずれない() {
    let words = ["保存", "Googleで検索", "表示", "New Tab"]
    let search = NameSearch(names: (0..<300).map { [words[$0 % 4], "\($0)"] })
    #expect(search.matches("hyouz") == (0..<300).filter { $0 % 4 == 2 })
    for index in [100, 257, 299] { #expect(search.matches("\(index)") == [index]) }
}
