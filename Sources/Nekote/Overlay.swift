import AppKit
import NekoteCore

/// 画面ごとに、透明な窓を重ねてラベルを描く。
final class Overlay {
    struct Item {
        let label: String
        let frame: CGRect
    }

    private let panels: [(panel: NSPanel, view: LabelView)]

    init(items: [Item], style: Config.Label) {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        panels = NSScreen.screens.compactMap { screen in
            // アクセシビリティの座標（左上が原点）での、この画面の範囲
            let area = CGRect(x: screen.frame.minX, y: primaryHeight - screen.frame.maxY,
                              width: screen.frame.width, height: screen.frame.height)
            let local = items
                .filter { area.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
                .map { Item(label: $0.label, frame: $0.frame.offsetBy(dx: -area.minX, dy: -area.minY)) }
            guard !local.isEmpty else { return nil }

            let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false
            panel.level = .screenSaver
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = false
            panel.ignoresMouseEvents = true
            panel.animationBehavior = .none
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            let view = LabelView(items: local, style: style)
            panel.contentView = view
            panel.setFrame(screen.frame, display: true)
            panel.orderFrontRegardless()
            return (panel, view)
        }
    }

    func update(typed: String) {
        for (_, view) in panels {
            view.typed = typed
            view.needsDisplay = true
        }
    }

    func close() {
        for (panel, _) in panels { panel.orderOut(nil) }
    }
}

/// ラベルの形。設定画面の見本でも使う。
enum LabelShape {
    static let paddingX: CGFloat = 3
    static let paddingY: CGFloat = 1
    static let cornerRadius: CGFloat = 4
    static let borderOpacity: CGFloat = 0.35
}

private final class LabelView: NSView {
    var typed = ""
    private let items: [Overlay.Item]
    private let font: NSFont
    private let text, typedText, background: NSColor

    init(items: [Overlay.Item], style: Config.Label) {
        self.items = items
        font = .monospacedSystemFont(ofSize: style.fontSize, weight: .bold)
        text = NSColor(hex: style.textColor)
        typedText = NSColor(hex: style.typedColor)
        background = NSColor(hex: style.backgroundColor)
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) は使わない") }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        for item in items where item.label.hasPrefix(typed) {
            let string = NSMutableAttributedString(
                string: item.label, attributes: [.font: font, .foregroundColor: text])
            string.addAttribute(.foregroundColor, value: typedText, range: NSRange(location: 0, length: typed.count))
            let size = string.size()
            var box = CGRect(x: item.frame.minX - LabelShape.paddingX,
                             y: item.frame.midY - size.height / 2 - LabelShape.paddingY,
                             width: size.width + LabelShape.paddingX * 2, height: size.height + LabelShape.paddingY * 2)
            // 小さな部品では中央に、大きな部品では左端に置く
            if item.frame.width < box.width * 2 { box.origin.x = item.frame.midX - box.width / 2 }
            box.origin.x = min(max(box.minX, 0), bounds.maxX - box.width)
            box.origin.y = min(max(box.minY, 0), bounds.maxY - box.height)
            box = box.integral

            let shape = NSBezierPath(roundedRect: box.insetBy(dx: 0.5, dy: 0.5),
                                     xRadius: LabelShape.cornerRadius, yRadius: LabelShape.cornerRadius)
            background.setFill()
            shape.fill()
            text.withAlphaComponent(LabelShape.borderOpacity).setStroke()
            shape.stroke()
            string.draw(at: CGPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2))
        }
    }
}

extension NSColor {
    convenience init(hex: String) {
        // Config.parse で確かめた文字列なので、必ず読める
        let rgb = RGB(hex: hex)!
        self.init(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }
}
