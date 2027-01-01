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

@Test func 左の一覧しか見つからなければウィンドウをスクロールする() {
    let list = CGRect(x: 100, y: 152, width: 183, height: 576)
    #expect(Layout.scrollArea([list], window: window) == window)
}

@Test func 四つに分かれていても全体が広ければその一つをスクロールする() {
    let size = CGSize(width: 340, height: 300)
    let panes = [(100, 100), (450, 100), (100, 420), (450, 420)].map { CGRect(origin: CGPoint(x: $0.0, y: $0.1), size: size) }
    #expect(Layout.scrollArea(panes, window: window) == panes[0])
}

@Test func スクロールする所かウィンドウの片方しかなければそれを使う() {
    let small = CGRect(x: 0, y: 0, width: 10, height: 10), large = CGRect(x: 0, y: 0, width: 20, height: 20)
    #expect(Layout.scrollArea([], window: window) == window)
    #expect(Layout.scrollArea([small, large], window: nil) == large)
    #expect(Layout.scrollArea([], window: nil) == nil)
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
