import ApplicationServices
import Foundation
import NekoteCore

/// 押せる部品の見えている範囲を集める。
struct TargetCollector {
    struct Outcome {
        private(set) var candidates: [Candidate] = []
        /// candidates と同じ並びの、部品そのもの
        private(set) var elements: [AXUIElement] = []
        /// スクロールできる所と、Web の画面の左右にある一覧。見えている範囲だけ。
        var scrollAreas: [CGRect] = []
        var window: CGRect?
        /// 文字を打てる状態の入力欄
        var focusedInput: AXUIElement?
        var visited = 0
        var hitLimit = false

        mutating func append(_ candidate: Candidate, _ element: AXUIElement) {
            candidates.append(candidate)
            elements.append(element)
        }
    }

    private static let timeLimit: TimeInterval = 1
    private static let attributes = [
        kAXRoleAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXChildrenAttribute, kAXVisibleRowsAttribute,
        kAXEnabledAttribute, kAXSubroleAttribute,
    ]

    private static let kinds: [String: Candidate.Kind] = [
        "AXButton": .control, "AXCheckBox": .control, "AXRadioButton": .control, "AXMenuButton": .control,
        "AXLink": .control, "AXTextField": .input, "AXTextArea": .input, "AXComboBox": .input,
        "AXDisclosureTriangle": .control, "AXMenuItem": .control, "AXMenuBarItem": .control,
        "AXDockItem": .control,
        "AXPopUpButton": .setting, "AXSlider": .setting, "AXIncrementor": .setting, "AXColorWell": .setting,
        "AXDateField": .setting, "AXTimeField": .setting,
        "AXRow": .row, "AXCell": .cell, "AXGroup": .group, "AXUnknown": .group,
        "AXImage": .content, "AXStaticText": .content,
    ]
    private static let pressActions: Set<String> = ["AXPress", "AXOpen", "AXPick"]
    /// 中身がはみ出しても見えない入れ物。
    private static let clipping = scrolling.union(["AXWindow"])
    private static let scrolling: Set<String> = ["AXScrollArea", "AXWebArea"]
    /// Web の画面では、一部だけがスクロールする所は分からないので、一覧によく使われる区画で代える。
    private static let sidebars: Set<String> = ["AXLandmarkNavigation", "AXLandmarkComplementary"]
    /// 中を読むとメニューが開いてしまうものと、行と中身が重なるもの。
    static let closed: Set<String> = ["AXMenuBarItem", "AXMenu", "AXColumn", "AXScrollBar"]

    private let deadline = Date().addingTimeInterval(timeLimit)
    private var outcome = Outcome()
    /// 1つの部品の返事を待つ時間（秒）。nil なら、決めない。
    private var replyLimit: Float?

    /// アプリの、メニューバーと前面のウィンドウから集める。
    static func collect(pid: pid_t) -> Outcome {
        var collector = TargetCollector()
        collector.run(pid: pid)
        return collector.outcome
    }

    /// roots の中から、area に見えているものを集める。
    static func collect(in roots: [AXUIElement], area: CGRect, replyLimit: Float) -> Outcome {
        var collector = TargetCollector()
        collector.replyLimit = replyLimit
        for root in roots { collector.visit(root, clip: area, parent: nil) }
        return collector.outcome
    }

    private mutating func run(pid: pid_t) {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, Float(Self.timeLimit))
        if let focused = app.element(kAXFocusedUIElementAttribute), Self.kinds[focused.role ?? ""] == .input {
            outcome.focusedInput = focused
        }
        // 固まったアプリで、問い合わせのたびに待つのを防ぐ
        guard Date() < deadline else {
            outcome.hitLimit = true
            return
        }
        if let menuBar = app.element(kAXMenuBarAttribute) { visit(menuBar, clip: .infinite, parent: nil) }
        if let window = app.element(kAXFocusedWindowAttribute) ?? app.element(kAXMainWindowAttribute) {
            visit(window, clip: .infinite, parent: nil)
        } else {
            // ウィンドウのない Finder のデスクトップなど
            for child in app.children where child.role == "AXScrollArea" {
                visit(child, clip: .infinite, parent: nil)
            }
        }
    }

    private mutating func visit(_ element: AXUIElement, clip: CGRect, parent: Int?, isInWindow: Bool = false) {
        guard Date() < deadline else {
            outcome.hitLimit = true
            return
        }
        // 待つ時間は、設定した部品にしか効かない
        if let replyLimit { AXUIElementSetMessagingTimeout(element, replyLimit) }
        guard let values = element.read(Self.attributes) else { return }
        outcome.visited += 1

        let role = values[0] as? String ?? ""
        let children = values[3] as? [AXUIElement] ?? []
        var visible = clip
        var parent = parent
        if let frame = AXUIElement.frame(position: values[1], size: values[2]), frame.width > 0, frame.height > 0 {
            let shown = frame.intersection(clip)
            let subrole = values[6] as? String
            guard !shown.isNull, shown.width > 2, shown.height > 2 else {
                // スイッチが隠れた設定の行を見分けるために、渡しておく
                if parent != nil, Self.kind(role: role, subrole: subrole) == .setting {
                    outcome.append(Candidate(
                        kind: .setting, frame: shown, size: frame.size, parent: parent, isUsable: false), element)
                }
                return
            }
            if Self.clipping.contains(role) { visible = shown }
            if Self.scrolling.contains(role) || Self.sidebars.contains(subrole ?? "") { outcome.scrollAreas.append(shown) }
            if role == kAXWindowRole { outcome.window = shown }
            // ウィンドウの題名の文字は、押せると申告していても、何も起きない
            let isTitle = isInWindow && role == "AXStaticText"
            if !isTitle, let kind = kind(of: element, role: role, subrole: subrole) {
                let isUsable = (values[5] as? Bool ?? true) && !Targets.isMostlyHidden(frame, shown: shown, kind: kind)
                outcome.append(Candidate(
                    kind: kind, frame: shown, size: frame.size, parent: parent, isUsable: isUsable,
                    isFocusable: isUsable && (kind == .group || kind == .cell) && isSettable(element, kAXFocusedAttribute),
                    childCount: children.count), element)
                parent = outcome.candidates.count - 1
            }
        }
        guard !Self.closed.contains(role) else { return }

        let rows = values[4] as? [AXUIElement] ?? []
        for child in rows.isEmpty ? children : rows {
            visit(child, clip: visible, parent: parent, isInWindow: role == kAXWindowRole)
        }
    }

    /// 役割だけで決まる種類。スイッチは、役割がチェックボックスでも、設定として扱う。
    private static func kind(role: String, subrole: String?) -> Candidate.Kind? {
        // Dock の区切り線
        if subrole == kAXSeparatorDockItemSubrole { return nil }
        let kind = kinds[role]
        return kind == .control && subrole == kAXSwitchSubrole ? .setting : kind
    }

    /// 押せないものは nil。
    private func kind(of element: AXUIElement, role: String, subrole: String?) -> Candidate.Kind? {
        guard let kind = Self.kind(role: role, subrole: subrole) else { return nil }
        switch kind {
        case .control, .setting:
            return kind
        case .input:
            // Finder のファイル名のように、ふだんは入力できないものは外す
            return role != kAXTextFieldRole || isSettable(element, kAXFocusedAttribute) ? .input : nil
        case .row:
            return isSettable(element, kAXSelectedAttribute) || isPressable(element) ? .row : nil
        case .cell, .group, .content:
            // 役割だけでは押せるか分からないので、できる操作を問い合わせる
            return isPressable(element) ? kind : nil
        }
    }

    private func isPressable(_ element: AXUIElement) -> Bool {
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success else { return false }
        return !Self.pressActions.isDisjoint(with: names as? [String] ?? [])
    }

    private func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
        var settable: DarwinBoolean = false
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success && settable.boolValue
    }
}
