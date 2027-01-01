import CoreGraphics
import Foundation
import Testing
@testable import NekoteCore

private let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
private let size = CGSize(width: 21, height: 18)

@Test func 選んだ角から少しはみ出して置く() {
    let frame = CGRect(x: 100, y: 100, width: 200, height: 60)
    #expect(LabelPosition.topLeft.place(size, on: frame) == CGRect(x: 93, y: 94, width: 21, height: 18))
    #expect(LabelPosition.topRight.place(size, on: frame) == CGRect(x: 286, y: 94, width: 21, height: 18))
    #expect(LabelPosition.bottomLeft.place(size, on: frame) == CGRect(x: 93, y: 148, width: 21, height: 18))
    #expect(LabelPosition.bottomRight.place(size, on: frame) == CGRect(x: 286, y: 148, width: 21, height: 18))
}

@Test(arguments: LabelPosition.allCases)
func 画面からはみ出さない(position: LabelPosition) {
    let corners = [CGPoint(x: 0, y: 0), CGPoint(x: 980, y: 0), CGPoint(x: 0, y: 780), CGPoint(x: 980, y: 780)]
    let frames = corners.map { CGRect(origin: $0, size: CGSize(width: 20, height: 20)) }
    for box in position.place(Array(repeating: size, count: 4), on: frames, in: screen) { #expect(screen.contains(box)) }
}

@Test(arguments: LabelPosition.allCases)
func 角がそろう部品のラベルは重ならない(position: LabelPosition) {
    // 検索欄と、その端にある虫めがねのボタンのような並び
    let field = CGRect(x: 100, y: 100, width: 212, height: 28)
    let button = CGRect(x: position == .topLeft || position == .bottomLeft ? 103 : 284, y: 100, width: 25, height: 28)
    let boxes = position.place([size, size], on: [field, button], in: screen)
    #expect(!boxes[0].insetBy(dx: 1, dy: 1).intersects(boxes[1]))
    #expect(boxes[1] == position.place(size, on: button).integral)
}

@Test func ずらす余地がなければ元の位置に置く() {
    let frames = Array(repeating: CGRect(x: 100, y: 100, width: 16, height: 16), count: 2)
    let boxes = LabelPosition.topLeft.place([size, size], on: frames, in: screen)
    #expect(boxes[0] == boxes[1])
}

@Test func 位置の設定を読む() throws {
    #expect(try Config.parse(Data("{}".utf8)).label.position == .topLeft)
    #expect(try Config.parse(Data(#"{"label": {"position": "bottomRight"}}"#.utf8)).label.position == .bottomRight)
    let error = #expect(throws: Config.Invalid.self) {
        try Config.parse(Data(#"{"label": {"position": "center"}}"#.utf8))
    }
    #expect(error?.message.contains("label.position") == true)
}
