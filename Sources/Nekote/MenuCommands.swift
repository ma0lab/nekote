import ApplicationServices
import Foundation
import NekoteCore

/// アプリのメニューにある、1つの操作
struct MenuCommand {
    let element: AXUIElement
    let title: String
    /// 入っているメニュー。外側から順に。
    let path: [String]
    let shortcut: String?

    /// 最近使った項目や履歴で、とても多くなることがある
    private static let timeLimit: TimeInterval = 1
    private static let attributes = [
        kAXRoleAttribute, kAXTitleAttribute, kAXEnabledAttribute, kAXChildrenAttribute,
        kAXMenuItemCmdCharAttribute, kAXMenuItemCmdGlyphAttribute, kAXMenuItemCmdModifiersAttribute,
    ]

    /// メニューを開かずに読む。間に合わないときのために、浅い所にあるものから読む。
    static func read(pid: pid_t, isCancelled: () -> Bool) -> [MenuCommand] {
        let deadline = Date().addingTimeInterval(timeLimit)
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, Float(timeLimit))
        guard let bar = app.element(kAXMenuBarAttribute) else { return [] }

        var commands: [MenuCommand] = []
        // 1つのメニューごとに分ける
        var level: [(elements: [AXUIElement], path: [String])] = [([bar], [])]
        while !level.isEmpty {
            var next: [(elements: [AXUIElement], path: [String])] = []
            for (elements, path) in level {
                var items: [(element: AXUIElement, title: String, values: [AnyObject])] = []
                for element in elements {
                    let rest = deadline.timeIntervalSinceNow
                    guard !isCancelled(), rest > 0 else { break }
                    AXUIElementSetMessagingTimeout(element, Float(rest))
                    guard let values = element.read(attributes) else { continue }
                    items.append((element, values[1] as? String ?? "", values))
                }
                // 確認を出す項目があるかを調べるために、選べないものも入れる
                let titles = Set(items.map(\.title))
                var previous: (key: MenuKey, title: String)?
                for (element, title, values) in items {
                    let children = values[3] as? [AXUIElement] ?? []
                    let isItem = values[0] as? String == kAXMenuItemRole
                    let key = MenuKey(
                        character: values[4] as? String, glyph: values[5] as? Int, modifiers: values[6] as? Int)
                    if children.isEmpty {
                        if key.isOnlyModifiers || !titles.isDisjoint(with: MenuKey.confirmed(title)) { continue }
                        if let previous, key.skipsConfirmation(title: title, after: previous.key, title: previous.title) {
                            continue
                        }
                    }
                    previous = (key, title)
                    if isItem, values[2] as? Bool == false { continue }
                    if !children.isEmpty {
                        next.append((children, title.isEmpty ? path : path + [title]))
                    } else if isItem, !title.isEmpty {
                        commands.append(MenuCommand(element: element, title: title, path: path, shortcut: key.text))
                    }
                }
            }
            level = next
        }
        return commands
    }
}
