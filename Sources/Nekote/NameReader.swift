import ApplicationServices
import Foundation
import NekoteCore

/// 部品の名前を読む。
struct NameReader {
    private typealias Found = (names: [String], kind: [String], children: [AXUIElement])

    private static let timeLimit: TimeInterval = 1
    /// 名前を探して、1つの部品の中を見る数の上限
    private static let visitLimit = 40
    /// これより長い文章は、初めだけを名前とみなす。
    private static let lengthLimit = 80
    private static let attributes = [
        kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute, kAXHelpAttribute,
        kAXRoleDescriptionAttribute, kAXChildrenAttribute, kAXRoleAttribute, kAXValueAttribute,
    ]
    /// 入力欄では、中に書かれた文章を読まない。
    private static let inputAttributes = Array(attributes.dropLast())

    private let deadline = Date().addingTimeInterval(timeLimit)
    private let replyLimit: TimeInterval
    private let isCancelled: () -> Bool

    /// 部品ごとの名前。間に合わなかった部品は、空になる。replyLimit は、1つの部品の返事を待つ時間（秒）。
    static func read(
        _ elements: [(element: AXUIElement, isInput: Bool)], replyLimit: TimeInterval = .infinity,
        isCancelled: @escaping () -> Bool
    ) -> [[String]] {
        let reader = NameReader(replyLimit: replyLimit, isCancelled: isCancelled)
        let found = elements.map { reader.read($0.element, attributes: $0.isInput ? inputAttributes : attributes) }
        // 中を読むのは時間がかかるので、全部の部品そのものを読んだあとにする
        return zip(elements, found).map { target, own in
            if !own.names.isEmpty { return own.names }
            let names = target.isInput ? [] : reader.names(in: own.children)
            // ウィンドウを閉じるボタンなどは、種類の説明だけを持つ
            return names.isEmpty ? own.kind : names
        }
    }

    private init(replyLimit: TimeInterval, isCancelled: @escaping () -> Bool) {
        self.replyLimit = replyLimit
        self.isCancelled = isCancelled
    }

    /// 名前のない部品の、中の文字。
    private func names(in children: [AXUIElement]) -> [String] {
        var names: [String] = []
        var parts = children
        var index = 0
        while index < parts.count, index < Self.visitLimit {
            let part = read(parts[index], attributes: Self.attributes)
            names += part.names
            parts += part.children
            index += 1
        }
        return names
    }

    private func read(_ element: AXUIElement, attributes: [String]) -> Found {
        let rest = deadline.timeIntervalSinceNow
        // 0 を渡すと、既定の長い待ち時間に戻ってしまう
        guard !isCancelled(), rest > 0 else { return ([], [], []) }
        AXUIElementSetMessagingTimeout(element, Float(min(rest, replyLimit)))
        guard let values = element.read(attributes) else { return ([], [], []) }
        let found = Dictionary(uniqueKeysWithValues: zip(attributes, values))
        func texts(_ wanted: [String]) -> [String] {
            wanted.compactMap { found[$0] as? String }.filter { !$0.isEmpty }.map { String($0.prefix(Self.lengthLimit)) }
        }
        let isClosed = TargetCollector.closed.contains(found[kAXRoleAttribute] as? String ?? "")
        return (
            texts([kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute, kAXHelpAttribute, kAXValueAttribute]),
            texts([kAXRoleDescriptionAttribute]),
            isClosed ? [] : found[kAXChildrenAttribute] as? [AXUIElement] ?? [])
    }
}
