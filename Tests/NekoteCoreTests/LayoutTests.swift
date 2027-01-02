import CoreGraphics
import Testing
@testable import NekoteCore

private let window = CGRect(x: 100, y: 100, width: 690, height: 628)

@Test func いちばん広い所を選ぶ() {
    let side = CGRect(x: 0, y: 0, width: 200, height: 800), main = CGRect(x: 200, y: 0, width: 900, height: 800)
    #expect(Layout.widest([side, main]) == main)
    #expect(Layout.widest([main, side]) == main)
    #expect(Layout.widest([]) == nil)
}

@Test func 左の一覧しか見つからなければウィンドウの残りもスクロールする() {
    let list = CGRect(x: 100, y: 152, width: 183, height: 576)
    let rest = CGRect(x: 283, y: 100, width: 507, height: 628)
    #expect(Layout.scrollAreas([list], window: window) == [rest, list])
}

@Test func 四つに分かれていても全体が広ければその中だけをスクロールする() {
    let size = CGSize(width: 340, height: 300)
    let panes = [(100, 100), (450, 100), (100, 420), (450, 420)].map { CGRect(origin: CGPoint(x: $0.0, y: $0.1), size: size) }
    #expect(Layout.scrollAreas(panes, window: window) == panes)
}

@Test func スクロールする所かウィンドウの片方しかなければそれを使う() {
    let small = CGRect(x: 0, y: 0, width: 10, height: 10), large = CGRect(x: 20, y: 0, width: 20, height: 20)
    #expect(Layout.scrollAreas([], window: window) == [window])
    #expect(Layout.scrollAreas([small, large], window: nil) == [large, small])
    #expect(Layout.scrollAreas([], window: nil).isEmpty)
}

@Test(arguments: [(1320, 714), (1000, 394), (900, 294)] as [(CGFloat, CGFloat)])
func 本文が一覧より狭くても左右の一覧を除いて先頭に並べる(pageWidth: CGFloat, mainWidth: CGFloat) {
    let page = CGRect(x: 45, y: 67, width: pageWidth, height: 767)
    let left = CGRect(x: 45, y: 67, width: 288, height: 767), leftList = CGRect(x: 45, y: 112, width: 287, height: 633)
    let right = CGRect(x: page.maxX - 319, y: 112, width: 319, height: 722)
    #expect(Layout.scrollAreas([page, page, left, leftList, right], window: page)
        == [CGRect(x: 332, y: 67, width: mainWidth, height: 767), right, leftList])
}

@Test func 端に並んだ二つの一覧も本文から除く() {
    let page = CGRect(x: 111, y: 39, width: 1316, height: 806)
    let servers = CGRect(x: 111, y: 72, width: 65, height: 729), channels = CGRect(x: 176, y: 72, width: 213, height: 773)
    #expect(Layout.scrollAreas([page, servers, channels], window: page)
        == [CGRect(x: 389, y: 39, width: 1038, height: 806), channels, servers])
}

@Test func 残りがとても狭くなるなら一覧を除かない() {
    let page = CGRect(x: 0, y: 0, width: 400, height: 600), list = CGRect(x: 0, y: 0, width: 250, height: 600)
    #expect(Layout.scrollAreas([page, list], window: page) == [page, list])
}

@Test func ページの中にある低いものは選ばない() {
    let page = CGRect(x: 0, y: 0, width: 1440, height: 800)
    let header = CGRect(x: 0, y: 0, width: 1440, height: 60), ad = CGRect(x: 600, y: 300, width: 300, height: 250)
    #expect(Layout.scrollAreas([page, header, ad], window: page) == [page])
}

@Test func 残りがほかの所で埋まっている入れ物は外す() {
    let three = CGRect(x: 200, y: 0, width: 690, height: 500)
    let thirds = [200, 430, 660].map { CGRect(x: $0, y: 0, width: 230, height: 500) }
    #expect(Layout.scrollAreas([three] + thirds, window: three) == thirds)

    let two = CGRect(x: 200, y: 0, width: 700, height: 500)
    let halves = [200, 550].map { CGRect(x: $0, y: 0, width: 350, height: 500) }
    #expect(Layout.scrollAreas([two] + halves, window: two) == halves)

    let page = CGRect(x: 0, y: 0, width: 1440, height: 800), main = CGRect(x: 288, y: 0, width: 864, height: 800)
    let lists = [0, 1152].map { CGRect(x: $0, y: 0, width: 288, height: 800) }
    #expect(Layout.scrollAreas([page, main] + lists, window: page) == [main] + lists)
}

@Test func 入れ物が中の列より高くても列だけを選ぶ() {
    let box = CGRect(x: 167, y: 560, width: 753, height: 288), side = CGRect(x: 20, y: 560, width: 146, height: 288)
    let columns = [(167, 48), (215, 245), (460, 245), (705, 215)].map { CGRect(x: $0.0, y: 648, width: $0.1, height: 200) }
    #expect(Layout.scrollAreas([side, box] + columns, window: CGRect(x: 20, y: 560, width: 900, height: 344))
        == [columns[1], columns[2], columns[3], side, columns[0]])
}

@Test func 見出しの下が一つの所で埋まったページは外す() {
    let page = CGRect(x: 0, y: 0, width: 1440, height: 800), list = CGRect(x: 0, y: 0, width: 288, height: 800)
    let body = CGRect(x: 288, y: 120, width: 1152, height: 680)
    #expect(Layout.scrollAreas([page, list, body], window: page) == [body, list])
}

@Test func 入れ子になった所を二度数えて入れ物を外さない() {
    let page = CGRect(x: 0, y: 0, width: 1440, height: 800)
    let nested = [620, 430, 300].map { CGRect(x: 40, y: 0, width: $0, height: 800) }
    #expect(Layout.scrollAreas([page] + nested, window: page).first == page)
}

@Test func 少しずつ狭い所が重なっていても全部は外さない() {
    func nested(_ heights: [CGFloat]) -> [CGRect] { heights.map { CGRect(x: 0, y: 0, width: 800, height: $0) } }
    #expect(Layout.scrollAreas(nested([1000, 720, 520]), window: nil) == nested([1000, 520]))
    #expect(Layout.scrollAreas(nested([1000, 705, 495]), window: nil) == nested([705]))
}

@Test func 外した所も合わせて広ければウィンドウを使わない() {
    let window = CGRect(x: 0, y: 0, width: 1000, height: 1000)
    let outer = CGRect(x: 0, y: 0, width: 1000, height: 400), inner = CGRect(x: 0, y: 0, width: 1000, height: 290)
    #expect(Layout.scrollAreas([outer, inner], window: window) == [inner])
}

@Test func とても細い所は選ばない() {
    let page = CGRect(x: 0, y: 0, width: 1440, height: 800), thin = CGRect(x: 0, y: 0, width: 8, height: 800)
    #expect(Layout.scrollAreas([page, thin], window: page) == [page])
}

@Test func 細い所が端にあってもウィンドウの本文を選べる() {
    let window = CGRect(x: 0, y: 0, width: 1440, height: 800), list = CGRect(x: 0, y: 0, width: 288, height: 800)
    let thins = [0, 1432].map { CGRect(x: $0, y: 0, width: 8, height: 800) }
    #expect(Layout.scrollAreas(thins, window: window) == [window])
    #expect(Layout.scrollAreas([list, thins[1]], window: window)
        == [CGRect(x: 288, y: 0, width: 1152, height: 800), list])
}

@Test func はみ出した所はいちばん広く見えている画面に切り取る() {
    let screens = [CGRect(x: 0, y: 0, width: 1000, height: 800), CGRect(x: 1000, y: 0, width: 1000, height: 800)]
    #expect(Layout.visiblePart(of: CGRect(x: 900, y: 600, width: 500, height: 900), on: screens)
        == CGRect(x: 1000, y: 600, width: 400, height: 200))
    #expect(Layout.visiblePart(of: CGRect(x: 100, y: 100, width: 300, height: 300), on: screens)
        == CGRect(x: 100, y: 100, width: 300, height: 300))
}

@Test(arguments: [CGRect(x: 0, y: 900, width: 100, height: 100), CGRect(x: 0, y: 800, width: 100, height: 100), .zero, .null])
func 画面に見えていなければ切り取れない(frame: CGRect) {
    #expect(Layout.visiblePart(of: frame, on: [CGRect(x: 0, y: 0, width: 1000, height: 800)]) == nil)
    #expect(Layout.visiblePart(of: frame, on: []) == nil)
}

@Test func はみ出して細い切れ端になった所は外す() {
    let screens = [CGRect(x: 0, y: 0, width: 1000, height: 800)]
    let main = CGRect(x: 980, y: 0, width: 700, height: 800), list = CGRect(x: 780, y: 0, width: 200, height: 800)
    #expect(Layout.visibleParts(of: [main, list], on: screens) == [list])
    #expect(Layout.visibleParts(of: [main], on: screens) == [CGRect(x: 980, y: 0, width: 20, height: 800)])
    #expect(Layout.visibleParts(of: [main, list], on: []).isEmpty)
}

@Test func 切り取って狭くなっても並びを変えない() {
    let main = CGRect(x: 900, y: 0, width: 700, height: 800), list = CGRect(x: 700, y: 0, width: 200, height: 800)
    #expect(Layout.visibleParts(of: [main, list], on: [CGRect(x: 0, y: 0, width: 1000, height: 800)])
        == [CGRect(x: 900, y: 0, width: 100, height: 800), list])
}

@Test func パレットは上の中央に置き選んだ部品を隠すなら空いている所へ移す() {
    let size = CGSize(width: 540, height: 400)
    func palette(avoiding selected: CGRect? = nil, size: CGSize = size) -> CGPoint {
        Layout.palette(size, avoiding: selected, on: screen).origin
    }
    #expect(palette() == CGPoint(x: 450, y: 162))
    #expect(palette(avoiding: CGRect(x: 20, y: 20, width: 50, height: 20)) == CGPoint(x: 450, y: 162))
    #expect(palette(avoiding: CGRect(x: 700, y: 300, width: 50, height: 20)) == CGPoint(x: 24, y: 162), "左")
    #expect(palette(avoiding: CGRect(x: 500, y: 300, width: 50, height: 20)) == CGPoint(x: 876, y: 162), "右")
    #expect(palette(avoiding: CGRect(x: 0, y: 200, width: 1440, height: 20)) == CGPoint(x: 450, y: 476), "下")
    #expect(palette(avoiding: screen) == CGPoint(x: 450, y: 162), "空いている所がない")
    func palette(avoiding selected: CGRect? = nil, others: [CGRect]) -> CGPoint {
        Layout.palette(size, avoiding: selected, others: others, on: screen).origin
    }
    let center = CGRect(x: 700, y: 300, width: 50, height: 20), left = CGRect(x: 30, y: 300, width: 50, height: 20)
    #expect(palette(others: [center]) == CGPoint(x: 24, y: 162))
    #expect(palette(others: [center, left]) == CGPoint(x: 876, y: 162), "ほかの部品も、できれば隠さない")
    #expect(palette(avoiding: left, others: [CGRect(x: 900, y: 170, width: 500, height: 700)]) == CGPoint(x: 450, y: 162),
            "選んでいる部品を隠さないことを先にする")
    #expect(palette(size: CGSize(width: 540, height: 800)).y == 76, "長い一覧は、下にはみ出さない高さまで上げる")
}

private let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)

@Test(arguments: [
    (CGRect(x: 1440, y: 213, width: 33, height: 504), CGPoint(x: 1439, y: 203), "右"),
    (CGRect(x: -33, y: 213, width: 33, height: 504), CGPoint(x: 0, y: 203), "左"),
    (CGRect(x: 300, y: 903, width: 840, height: 60), CGPoint(x: 290, y: 899), "下"),
    (CGRect(x: 1440, y: 12, width: 33, height: 860), CGPoint(x: 1439, y: 882), "手前に余りがない"),
    (CGRect(x: 1440, y: 5, width: 33, height: 890), CGPoint(x: 1439, y: 450), "どちらにも余りがない"),
])
func 隠れたDockを出すにはアイコンを避けた画面の端へ動かす(dock: CGRect, edge: CGPoint, name: String) {
    #expect(Layout.dockEdge(for: dock, on: [screen]) == edge, "\(name)")
}

@Test func 見えているDockのためにはポインタを動かさない() {
    #expect(Layout.dockEdge(for: CGRect(x: 1397, y: 213, width: 33, height: 504), on: [screen]) == nil)
    #expect(Layout.dockEdge(for: CGRect(x: 300, y: 830, width: 840, height: 60), on: [screen]) == nil)
}

@Test func 画面が2つのときは隠れたDockに接している画面を選ぶ() {
    let second = CGRect(x: 1440, y: -180, width: 1920, height: 1080)
    let right = CGRect(x: 3360, y: 100, width: 33, height: 504)
    #expect(Layout.dockEdge(for: right, on: [screen, second]) == CGPoint(x: 3359, y: 90))
    let bottom = CGRect(x: 2000, y: 902, width: 800, height: 60)
    #expect(Layout.dockEdge(for: bottom, on: [screen, second]) == CGPoint(x: 1990, y: 899))
}
