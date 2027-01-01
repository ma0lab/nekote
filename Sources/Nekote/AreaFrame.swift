import AppKit
import NekoteCore

/// スクロールする所を囲む枠。ふわっと出て、自分で見えなくなる。窓は close() で片づける。
final class AreaFrame {
    private static let duration: TimeInterval = 1.2
    /// 出終わる時点と、消え始める時点（全体を1とした割合）
    private static let appeared = 0.15, fading = 0.65
    private static let lineWidth: CGFloat = 3, edgeWidth: CGFloat = 1.5

    private let panel: NSPanel

    /// area は、1つの画面に収まっていること。
    init(area: CGRect, style: Config.Label) {
        panel = .overlay(frame: area.flipped)
        let view = NSView()
        view.wantsLayer = true
        panel.contentView = view
        let layer = CALayer()
        layer.opacity = 0
        // 明るい所でも暗い所でも見えるように、背景の色で縁取る
        let edged = Self.lineWidth + Self.edgeWidth * 2
        for (color, width, inset) in [
            (style.backgroundColor, edged, 0), (style.textColor, Self.lineWidth, Self.edgeWidth),
        ] {
            let line = CALayer()
            line.frame = CGRect(origin: .zero, size: area.size)
                .insetBy(dx: min(inset, area.width / 2), dy: min(inset, area.height / 2))
            line.borderColor = NSColor(hex: color).cgColor
            line.borderWidth = width
            line.cornerRadius = 8
            layer.addSublayer(line)
        }
        view.layer?.addSublayer(layer)
        panel.orderFrontRegardless()

        let flash = CAKeyframeAnimation(keyPath: "opacity")
        flash.values = [0, 1, 1, 0]
        flash.keyTimes = [0, Self.appeared as NSNumber, Self.fading as NSNumber, 1]
        flash.duration = Self.duration
        layer.add(flash, forKey: nil)
    }

    func close() { panel.orderOut(nil) }
}
