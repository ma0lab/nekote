import AppKit
import NekoteCore

/// 名前で探している間の表示。画面を暗くして、当てはまる部品だけを明るく残し、打った文字を下に出す。
final class SearchOverlay {
    struct State {
        var typed = ""
        /// 名前を読み終わった。それまでは、当てはまる数を出さない。
        var isReady = false
        /// 当てはまる部品。画面の座標で。
        var frames: [CGRect] = []
        /// frames のうち、return で押すもの
        var selected = 0
    }

    private let panels: [(panel: NSPanel, view: SearchView)]

    /// targets は、探す相手になる部品。window は、探している窓。
    init(targets: [CGRect], window: CGRect?, style: Config.Label) {
        let screens = NSScreen.screens.filter { screen in
            targets.contains { screen.accessibilityFrame.contains(CGPoint(x: $0.midX, y: $0.midY)) }
        }
        let areas = screens.map(\.accessibilityFrame)
        // 窓がはみ出していると、中心がどの画面にもないことがある
        let searched = window.flatMap { Layout.visiblePart(of: $0, on: areas) } ?? areas.first
        panels = screens.map { screen in
            let panel = NSPanel.overlay(frame: screen.frame)
            let area = screen.accessibilityFrame
            let view = SearchView(
                area: area, searched: searched.flatMap { area.contains($0) ? $0 : nil }, style: style)
            panel.contentView = view
            panel.orderFrontRegardless()
            return (panel, view)
        }
    }

    func update(_ state: State) {
        for (_, view) in panels {
            view.state = state
            view.needsDisplay = true
        }
    }

    func close() {
        for (panel, _) in panels { panel.orderOut(nil) }
    }
}

private final class SearchView: NSView {
    var state = SearchOverlay.State()
    private let area: CGRect
    /// 探している窓。打った文字は、この中に出す。ほかの画面では nil。
    private let searched: CGRect?
    private let text, typedText, background: NSColor

    private static let shade = NSColor.black.withAlphaComponent(0.45)
    private static let highlight = NSColor(hex: Config().label.backgroundColor)
    private static let font = NSFont.systemFont(ofSize: 18, weight: .medium)
    private static let typedFont = NSFont.monospacedSystemFont(ofSize: 18, weight: .semibold)

    init(area: CGRect, searched: CGRect?, style: Config.Label) {
        self.area = area
        self.searched = searched
        // 続けて押すモードのラベルと同じく、文字と背景の色を入れ替える
        text = NSColor(hex: style.backgroundColor)
        typedText = NSColor(hex: style.typedColor)
        background = NSColor(hex: style.textColor)
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) は使わない") }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let frames = state.frames.map { $0.offsetBy(dx: -area.minX, dy: -area.minY).insetBy(dx: -2, dy: -2) }
        Self.shade.setFill()
        bounds.fill()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.compositingOperation = .clear
        for frame in frames { Self.shape(frame).fill() }
        NSGraphicsContext.restoreGraphicsState()

        for (index, frame) in frames.enumerated() where index != state.selected { stroke(frame, Self.highlight, width: 1.5) }
        if frames.indices.contains(state.selected) {
            let frame = frames[state.selected]
            Self.highlight.withAlphaComponent(0.25).setFill()
            Self.shape(frame).fill()
            stroke(frame.insetBy(dx: -1, dy: -1), .black, width: 6)
            stroke(frame.insetBy(dx: -1, dy: -1), Self.highlight, width: 3.5)
        }
        drawBox()
    }

    private static func shape(_ frame: CGRect) -> NSBezierPath { NSBezierPath(roundedRect: frame, xRadius: 6, yRadius: 6) }

    private func stroke(_ frame: CGRect, _ color: NSColor, width: CGFloat) {
        let path = Self.shape(frame)
        path.lineWidth = width
        color.setStroke()
        path.stroke()
    }

    private func drawBox() {
        guard let searched else { return }
        let line = NSMutableAttributedString(
            string: Language.text("Name", "名前") + "  ", attributes: [.font: Self.font, .foregroundColor: text])
        line.append(NSAttributedString(
            string: state.typed + "|", attributes: [.font: Self.typedFont, .foregroundColor: typedText]))
        let position = state.frames.isEmpty ? 0 : state.selected + 1
        let count = NSAttributedString(
            string: state.typed.isEmpty || !state.isReady ? "" : "\(position)/\(state.frames.count)",
            attributes: [.font: Self.font, .foregroundColor: text])

        let selected = state.frames.indices.contains(state.selected) ? state.frames[state.selected] : nil
        let size = CGSize(width: max(320, line.size().width + count.size().width + 56), height: 46)
        let box = Layout.searchBox(size, in: searched, avoiding: selected, on: area).offsetBy(dx: -area.minX, dy: -area.minY)
        let shape = NSBezierPath(roundedRect: box, xRadius: 11, yRadius: 11)
        background.setFill()
        shape.fill()
        text.withAlphaComponent(LabelShape.borderOpacity).setStroke()
        shape.stroke()
        line.draw(at: CGPoint(x: box.minX + 16, y: box.midY - line.size().height / 2))
        count.draw(at: CGPoint(x: box.maxX - 16 - count.size().width, y: box.midY - count.size().height / 2))
    }
}
