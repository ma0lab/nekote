import CoreGraphics
import Testing
@testable import NekoteCore

/// 画面の右にある Dock を、左端の位置で順に見せた結果
private func saw(_ positions: [CGFloat]) -> [Bool] {
    var watch = DockWatch(screens: [CGRect(x: 0, y: 0, width: 1440, height: 900)])
    return positions.map { watch.saw(CGRect(x: $0, y: 213, width: 33, height: 504)) }
}

@Test func 初めから出ているDockは二回見れば分かる() {
    #expect(saw([1397, 1397]) == [false, true])
}

@Test func 隠れた所から出るDockは止まるまで待つ() {
    #expect(saw([1440, 1440, 1420, 1405, 1397, 1397]) == [false, false, false, false, false, true])
}

@Test func 隠れる途中から戻るDockも止まるまで待つ() {
    #expect(saw([1410, 1430, 1415, 1397, 1397]) == [false, false, false, false, true])
}

@Test func 隠れたままのDockは出たとみなさない() {
    #expect(saw([1440, 1440, 1440]) == [false, false, false])
}
