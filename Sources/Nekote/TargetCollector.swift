import ApplicationServices
import Foundation
import NekoteCore

/// 前面のアプリから、押せる部品の見えている範囲を集める。
struct TargetCollector {
    struct Outcome {
        var candidates: [Candidate] = []
        var visited = 0
        var hitLimit = false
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
        "AXPopUpButton": .setting, "AXSlider": .setting, "AXIncrementor": .setting, "AXColorWell": .setting,
        "AXDateField": .setting, "AXTimeField": .setting,
        "AXRow": .row, "AXCell": .cell, "AXGroup": .group, "AXUnknown": .group,
        "AXImage": .content, "AXStaticText": .content,
    ]
    private static let pressActions: Set<String> = ["AXPress", "AXOpen", "AXPick"]
    /// 中身がはみ出しても見えない入れ物。
    private static let clipping: Set<String> = ["AXWindow", "AXScrollArea", "AXWebArea"]
    /// 中を読むとメニューが開いてしまうものと、行と中身が重なるもの。
    private static let closed: Set<String> = ["AXMenuBarItem", "AXMenu", "AXColumn", "AXScrollBar"]

    private let deadline = Date().addingTimeInterval(timeLimit)
    private var outcome = Outcome()

    static func collect(pid: pid_t) -> Outcome {
        var collector = TargetCollector()
        collector.run(pid: pid)
        return collector.outcome
    }

    private mutating func run(pid: pid_t) {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, Float(Self.timeLimit))
        if let menuBar = element(app, kAXMenuBarAttribute) { visit(menuBar, clip: .infinite, parent: nil) }
        if let window = element(app, kAXFocusedWindowAttribute) ?? element(app, kAXMainWindowAttribute) {
            visit(window, clip: .infinite, parent: nil)
        } else {
            // ウィンドウのない Finder のデスクトップなど
            for child in children(of: app) where role(of: child) == "AXScrollArea" {
                visit(child, clip: .infinite, parent: nil)
            }
        }
    }

    private mutating func visit(_ element: AXUIElement, clip: CGRect, parent: Int?, isInWindow: Bool = false) {
        guard Date() < deadline else {
            outcome.hitLimit = true
            return
        }
        var result: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, Self.attributes as CFArray, [], &result) == .success,
              let values = result as? [AnyObject], values.count == Self.attributes.count else { return }
        outcome.visited += 1

        let role = values[0] as? String ?? ""
        let children = values[3] as? [AXUIElement] ?? []
        var visible = clip
        var parent = parent
        if let frame = Self.frame(position: values[1], size: values[2]), frame.width > 0, frame.height > 0 {
            let shown = frame.intersection(clip)
            let subrole = values[6] as? String
            guard !shown.isNull, shown.width > 2, shown.height > 2 else {
                // スイッチが隠れた設定の行を見分けるために、渡しておく
                if parent != nil, Self.kind(role: role, subrole: subrole) == .setting {
                    outcome.candidates.append(Candidate(
                        kind: .setting, frame: shown, size: frame.size, parent: parent, isUsable: false))
                }
                return
            }
            if Self.clipping.contains(role) { visible = shown }
            // ウィンドウの題名の文字は、押せると申告していても、何も起きない
            let isTitle = isInWindow && role == "AXStaticText"
            if !isTitle, let kind = kind(of: element, role: role, subrole: subrole) {
                let isUsable = (values[5] as? Bool ?? true) && !Targets.isMostlyHidden(frame, shown: shown, kind: kind)
                outcome.candidates.append(Candidate(
                    kind: kind, frame: shown, size: frame.size, parent: parent, isUsable: isUsable,
                    isFocusable: isUsable && (kind == .group || kind == .cell) && isSettable(element, kAXFocusedAttribute),
                    childCount: children.count))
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

    private static func frame(position: AnyObject, size: AnyObject) -> CGRect? {
        guard CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        return CGRect(origin: origin, size: extent)
    }

    private func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    private func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = value(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private func children(of element: AXUIElement) -> [AXUIElement] {
        value(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private func role(of element: AXUIElement) -> String? {
        value(element, kAXRoleAttribute) as? String
    }
}
