import CoreGraphics

/// 隠れていた Dock が、画面に出て止まったかを見分ける。
public struct DockWatch {
    private let screens: [CGRect]
    /// 直前に見た位置
    private var last: CGRect?

    public init(screens: [CGRect]) {
        self.screens = screens
    }

    /// 画面に見えていて、2回続けて同じ位置なら true を返す。
    public mutating func saw(_ frame: CGRect) -> Bool {
        defer { last = frame }
        return frame == last && Layout.isMostlyVisible(frame, on: screens)
    }
}
