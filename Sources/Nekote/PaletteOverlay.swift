import AppKit
import NekoteCore

/// パレットの表示。打った文字と、当てはまるものの一覧を出す。部品を選んでいる間は、画面を暗くして、その部品を光らせる。
final class PaletteOverlay {
    struct Row {
        let title: String
        /// 入っているメニュー
        var place = ""
        var shortcut: String?
        var icon: NSImage?
        /// ⌘ を押している間に出す数字
        var number: Int?
    }

    struct Section {
        let title: String
        /// 当てはまる数。全部は出していないことがある。
        let count: Int
        let rows: [Row]
        /// rows のうち、return で選ぶもの
        let selected: Int?
    }

    /// 当てはまる部品
    struct Target {
        /// 画面の座標で
        let frame: CGRect
        /// 一覧に出ている
        let isListed: Bool
        /// ⌘ を押している間に出す数字。一覧の行と同じもの。
        let number: Int?
    }

    struct State {
        var typed = ""
        /// 読み終わった。それまでは、見つからなくても、そう出さない。
        var isReady = false
        var sections: [Section] = []
        var targets: [Target] = []
        /// targets のうち、return で押すもの。部品ではないものを選んでいれば nil。
        var selected: Int?
    }

    private let panels: [(panel: NSPanel, view: PaletteView)]

    /// window は、前面の窓。それがある画面に出す。
    init(window: CGRect?) {
        let screens = NSScreen.screens
        let areas = screens.map(\.accessibilityFrame)
        let home = window.flatMap { Layout.visiblePart(of: $0, on: areas) } ?? areas.first ?? .zero
        panels = zip(screens, areas).map { screen, area in
            let panel = NSPanel.overlay(frame: screen.frame)
            let view = PaletteView(area: area, hasPalette: area.contains(home))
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

private final class PaletteView: NSView {
    var state = PaletteOverlay.State()
    private let area: CGRect
    private let hasPalette: Bool

    private static let shade = NSColor.black.withAlphaComponent(0.45)
    private static let highlight = NSColor(hex: "#FFD54A"), onHighlight = NSColor(hex: "#1C1C1E")
    private static let background = NSColor(hex: "#1C1C1E"), line = NSColor.white.withAlphaComponent(0.14)
    private static let faint = NSColor(hex: "#A4A4AA"), onHighlightFaint = NSColor(hex: "#5B4A10")
    private static let typedFont = NSFont.monospacedSystemFont(ofSize: 21, weight: .semibold)
    private static let titleFont = NSFont.systemFont(ofSize: 15), selectedFont = NSFont.systemFont(ofSize: 15, weight: .semibold)
    private static let numberFont = NSFont.monospacedSystemFont(ofSize: 13, weight: .bold), numberSize = CGSize(width: 21, height: 21)
    private static let smallFont = NSFont.systemFont(ofSize: 11.5), shortcutFont = NSFont.systemFont(ofSize: 13)

    private static let width: CGFloat = 540, inputHeight: CGFloat = 56, headerHeight: CGFloat = 29, rowHeight: CGFloat = 36
    /// 種類の区切りと、一番下の余白
    private static let gap: CGFloat = 8
    private static let edge: CGFloat = 20, rowInset: CGFloat = 8

    init(area: CGRect, hasPalette: Bool) {
        self.area = area
        self.hasPalette = hasPalette
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) は使わない") }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let frames = state.targets.map { $0.frame.offsetBy(dx: -area.minX, dy: -area.minY).insetBy(dx: -2, dy: -2) }
        let selected = state.selected.map { frames[$0] }
        let numbers = zip(state.targets, frames).compactMap { target, frame in target.number.map { ($0, frame) } }
        if selected != nil || !numbers.isEmpty { drawTargets(frames, selected) }
        // 別の画面の部品に付けると、この画面の端に出てしまう
        let local = numbers.filter { bounds.contains(CGPoint(x: $0.1.midX, y: $0.1.midY)) }
        let boxes = LabelPosition.topLeft.place(local.map { _ in Self.numberSize }, on: local.map(\.1), in: bounds)
        for ((number, _), box) in zip(local, boxes) { draw(number, isOnHighlight: false, in: box) }
        if hasPalette {
            drawPalette(avoiding: selected, others: zip(state.targets, frames).filter(\.0.isListed).map(\.1))
        }
    }

    private func drawTargets(_ frames: [CGRect], _ selected: CGRect?) {
        Self.shade.setFill()
        bounds.fill()
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current?.compositingOperation = .clear
        for frame in frames { Self.shape(frame).fill() }
        NSGraphicsContext.restoreGraphicsState()

        for frame in frames where frame != selected { stroke(frame, Self.highlight, width: 1.5) }
        guard let selected else { return }
        Self.highlight.withAlphaComponent(0.25).setFill()
        Self.shape(selected).fill()
        stroke(selected.insetBy(dx: -1, dy: -1), .black, width: 6)
        stroke(selected.insetBy(dx: -1, dy: -1), Self.highlight, width: 3.5)
    }

    private static func shape(_ frame: CGRect, radius: CGFloat = 6) -> NSBezierPath {
        NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius)
    }

    private func stroke(_ frame: CGRect, _ color: NSColor, width: CGFloat) {
        let path = Self.shape(frame)
        path.lineWidth = width
        color.setStroke()
        path.stroke()
    }

    private func drawPalette(avoiding selected: CGRect?, others: [CGRect]) {
        let isEmpty = state.isReady && state.sections.isEmpty && !state.typed.isEmpty
        let list = state.sections.reduce(0) { $0 + Self.headerHeight + Self.rowHeight * CGFloat($1.rows.count) + Self.gap }
        let size = CGSize(width: Self.width, height: Self.inputHeight + (isEmpty ? Self.rowHeight + Self.gap : list))
        let box = Layout.palette(size, avoiding: selected, others: others, on: bounds)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = .black.withAlphaComponent(0.4)
        shadow.shadowBlurRadius = 30
        shadow.shadowOffset = CGSize(width: 0, height: -10)
        shadow.set()
        Self.background.setFill()
        Self.shape(box, radius: 14).fill()
        NSGraphicsContext.restoreGraphicsState()

        let input = CGRect(x: box.minX, y: box.minY, width: box.width, height: Self.inputHeight)
        draw(state.typed + "|", Self.typedFont, Self.highlight, in: input.insetBy(dx: Self.edge, dy: 0))
        var y = input.maxY
        if isEmpty {
            let row = CGRect(x: box.minX, y: y, width: box.width, height: Self.rowHeight)
            draw(Language.text("Nothing found", "見つかりません"), Self.titleFont, Self.faint, in: row.insetBy(dx: Self.edge, dy: 0))
        }
        for section in state.sections {
            Self.line.setFill()
            CGRect(x: box.minX, y: y, width: box.width, height: 1).fill()
            let header = CGRect(x: box.minX, y: y + 3, width: box.width, height: Self.headerHeight - 3).insetBy(dx: Self.edge, dy: 0)
            draw(section.title, Self.smallFont, Self.faint, in: header)
            if section.count > section.rows.count {
                draw(Language.text("\(section.count) found", "\(section.count)件"), Self.smallFont, Self.faint, in: header, isTrailing: true)
            }
            y += Self.headerHeight
            for (index, row) in section.rows.enumerated() {
                draw(row, isSelected: index == section.selected, in: CGRect(
                    x: box.minX, y: y, width: box.width, height: Self.rowHeight).insetBy(dx: Self.rowInset, dy: 0))
                y += Self.rowHeight
            }
            y += Self.gap
        }
    }

    private func draw(_ row: PaletteOverlay.Row, isSelected: Bool, in frame: CGRect) {
        if isSelected {
            Self.highlight.setFill()
            Self.shape(frame, radius: 8).fill()
        }
        let text = isSelected ? Self.onHighlight : .white, faint = isSelected ? Self.onHighlightFaint : Self.faint
        var rest = frame.insetBy(dx: Self.edge - Self.rowInset, dy: 0)
        if let number = row.number {
            let size = Self.numberSize
            draw(number, isOnHighlight: isSelected, in: CGRect(
                x: rest.minX, y: rest.midY - size.height / 2, width: size.width, height: size.height))
            rest = rest.divided(atDistance: size.width + 10, from: .minXEdge).remainder
        }
        if let icon = row.icon {
            let side: CGFloat = 24
            icon.draw(in: CGRect(x: rest.minX, y: rest.midY - side / 2, width: side, height: side), from: .zero,
                      operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            rest = rest.divided(atDistance: side + 10, from: .minXEdge).remainder
        }
        let hint = row.shortcut ?? (isSelected ? "return" : "")
        let hintWidth = draw(hint, Self.shortcutFont, faint, in: rest, isTrailing: true)
        rest.size.width -= hintWidth + 12
        let titleWidth = draw(row.title, isSelected ? Self.selectedFont : Self.titleFont, text, in: rest)
        draw(row.place, Self.smallFont, faint, in: rest.divided(atDistance: titleWidth + 10, from: .minXEdge).remainder)
    }

    private func draw(_ number: Int, isOnHighlight: Bool, in box: CGRect) {
        let shape = Self.shape(box.insetBy(dx: 0.5, dy: 0.5), radius: 5)
        (isOnHighlight ? Self.onHighlight : Self.highlight).setFill()
        shape.fill()
        Self.onHighlight.setStroke()
        shape.stroke()
        let text = NSAttributedString(string: "\(number)", attributes: [
            .font: Self.numberFont, .foregroundColor: isOnHighlight ? Self.highlight : Self.onHighlight,
        ])
        let size = text.size()
        text.draw(at: CGPoint(x: box.midX - size.width / 2, y: box.midY - size.height / 2))
    }

    /// 上下の中央に1行で書いて、幅を返す。入りきらなければ、終わりを省く。
    @discardableResult
    private func draw(_ text: String, _ font: NSFont, _ color: NSColor, in frame: CGRect, isTrailing: Bool = false) -> CGFloat {
        guard !text.isEmpty, frame.width > 0 else { return 0 }
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byTruncatingTail
        // 改行の入った名前がある
        let string = NSAttributedString(
            string: text.replacingOccurrences(of: "\n", with: " "),
            attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
        let size = string.size(), width = min(ceil(size.width), frame.width)
        string.draw(in: CGRect(
            x: isTrailing ? frame.maxX - width : frame.minX, y: frame.midY - size.height / 2, width: width, height: size.height))
        return width
    }
}
