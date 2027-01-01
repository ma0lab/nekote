import ApplicationServices
import Foundation

/// 前面のアプリから、押せる部品の見えている範囲を集める。
struct TargetCollector {
    struct Outcome {
        var frames: [CGRect] = []
        var visited = 0
        var hitLimit = false
    }

    private static let timeLimit: TimeInterval = 1
    private static let attributes = [
        kAXRoleAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXChildrenAttribute, kAXVisibleRowsAttribute,
    ] as CFArray

    private static let clickable: Set<String> = [
        "AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXLink", "AXTextField",
        "AXTextArea", "AXComboBox", "AXDisclosureTriangle", "AXSlider", "AXIncrementor", "AXColorWell",
        "AXMenuItem", "AXMenuBarItem", "AXRow", "AXDateField", "AXTimeField",
    ]
    /// 役割だけでは押せるか分からないもの。できる操作を問い合わせて決める。
    private static let ambiguous: Set<String> = ["AXGroup", "AXImage", "AXStaticText", "AXCell", "AXUnknown"]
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
        if let menuBar = element(app, kAXMenuBarAttribute) { visit(menuBar, clip: .infinite) }
        if let window = element(app, kAXFocusedWindowAttribute) ?? element(app, kAXMainWindowAttribute) {
            visit(window, clip: .infinite)
        } else {
            // ウィンドウのない Finder のデスクトップなど
            for child in children(of: app) where role(of: child) == "AXScrollArea" { visit(child, clip: .infinite) }
        }
    }

    private mutating func visit(_ element: AXUIElement, clip: CGRect) {
        guard Date() < deadline else {
            outcome.hitLimit = true
            return
        }
        var result: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, Self.attributes, [], &result) == .success,
              let values = result as? [AnyObject], values.count == 5 else { return }
        outcome.visited += 1

        let role = values[0] as? String ?? ""
        var visible = clip
        if let frame = Self.frame(position: values[1], size: values[2]), frame.width > 0, frame.height > 0 {
            let shown = frame.intersection(clip)
            guard !shown.isNull, shown.width > 2, shown.height > 2 else { return }
            if Self.clipping.contains(role) { visible = shown }
            if isClickable(element, role: role) { outcome.frames.append(shown) }
        }
        guard !Self.closed.contains(role) else { return }

        let rows = values[4] as? [AXUIElement] ?? []
        let children = rows.isEmpty ? values[3] as? [AXUIElement] ?? [] : rows
        for child in children { visit(child, clip: visible) }
    }

    private func isClickable(_ element: AXUIElement, role: String) -> Bool {
        if Self.clickable.contains(role) { return true }
        guard Self.ambiguous.contains(role) else { return false }
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success else { return false }
        return !Self.pressActions.isDisjoint(with: names as? [String] ?? [])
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
