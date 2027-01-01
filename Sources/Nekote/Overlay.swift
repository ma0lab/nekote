import AppKit
import NekoteCore

/// 画面ごとに、透明な窓を重ねてラベルを描く。
final class Overlay {
    struct Item {
        let label: String
        let frame: CGRect
    }

    private let panels: [(panel: NSPanel, view: LabelView)]

    init(items: [Item], style: Config.Label, isInverted: Bool = false) {
        panels = NSScreen.screens.compactMap { screen in
            let area = screen.accessibilityFrame
            let local = items
                .filter { area.contains(CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
                .map { Item(label: $0.label, frame: $0.frame.offsetBy(dx: -area.minX, dy: -area.minY)) }
            guard !local.isEmpty else { return nil }

            let panel = NSPanel.overlay(frame: screen.frame)
            let view = LabelView(items: local, style: style, bounds: CGRect(origin: .zero, size: area.size))
            view.isInverted = isInverted
            panel.contentView = view
            return (panel, view)
        }
        show()
    }

    func show() {
        for (panel, _) in panels { panel.orderFrontRegardless() }
    }

    /// 続けて押すモードの間は、文字と背景の色を入れ替える。
    func update(typed: String, isInverted: Bool) {
        for (_, view) in panels {
            view.typed = typed
            view.isInverted = isInverted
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

    static func font(size: Double) -> NSFont { .monospacedSystemFont(ofSize: size, weight: .bold) }

    static func size(of text: String, font: NSFont) -> CGSize {
        let size = (text as NSString).size(withAttributes: [.font: font])
        return CGSize(width: size.width + paddingX * 2, height: size.height + paddingY * 2)
    }
}

private final class LabelView: NSView {
    var typed = ""
    var isInverted = false
    private let labels: [(text: String, box: CGRect)]
    private let font: NSFont
    private let text, typedText, background: NSColor

    init(items: [Overlay.Item], style: Config.Label, bounds: CGRect) {
        let font = LabelShape.font(size: style.fontSize)
        // 等幅なので、大きさは文字数で決まる
        let sizeByLength = Dictionary(items.map { ($0.label.count, $0.label) }, uniquingKeysWith: { first, _ in first })
            .mapValues { LabelShape.size(of: $0, font: font) }
        let sizes = items.map { sizeByLength[$0.label.count]! }
        let boxes = style.position.place(sizes, on: items.map(\.frame), in: bounds)
        labels = zip(items, boxes).map { ($0.label, $1) }
        self.font = font
        text = NSColor(hex: style.textColor)
        typedText = NSColor(hex: style.typedColor)
        background = NSColor(hex: style.backgroundColor)
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) は使わない") }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let (text, background) = isInverted ? (background, text) : (text, background)
        for label in labels where label.text.hasPrefix(typed) {
            let string = NSMutableAttributedString(
                string: label.text, attributes: [.font: font, .foregroundColor: text])
            string.addAttribute(.foregroundColor, value: typedText, range: NSRange(location: 0, length: typed.count))
            let size = string.size()
            let shape = NSBezierPath(roundedRect: label.box.insetBy(dx: 0.5, dy: 0.5),
                                     xRadius: LabelShape.cornerRadius, yRadius: LabelShape.cornerRadius)
            background.setFill()
            shape.fill()
            text.withAlphaComponent(LabelShape.borderOpacity).setStroke()
            shape.stroke()
            string.draw(at: CGPoint(x: label.box.midX - size.width / 2, y: label.box.midY - size.height / 2))
        }
    }
}

extension NSPanel {
    /// どのアプリよりも手前に出て、操作の邪魔をしない、透明な窓
    static func overlay(frame: CGRect) -> NSPanel {
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.level = .screenSaver
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.setFrame(frame, display: true)
        return panel
    }
}

extension NSScreen {
    /// アクセシビリティの座標（左上が原点）での、この画面の範囲
    var accessibilityFrame: CGRect { frame.flipped }
}

extension CGRect {
    /// AppKit の座標（左下が原点）とアクセシビリティの座標（左上が原点）を、互いに変える
    var flipped: CGRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: minX, y: primaryHeight - maxY, width: width, height: height)
    }
}

extension NSColor {
    convenience init(hex: String) {
        // Config.parse で確かめた文字列なので、必ず読める
        let rgb = RGB(hex: hex)!
        self.init(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }
}
