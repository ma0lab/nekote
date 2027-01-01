import AppKit
import NekoteCore

/// ラベルを出している間だけ、キー入力を横取りする。
final class KeyCapture {
    enum Modifier { case shift, command }

    enum Key: Equatable {
        case character(Character, Modifier?)
        case delete, escape, space, tab, other
        /// ⌘ などと一緒に押されたキー。横取りせず、そのまま通す。
        case shortcut(keyCode: UInt16)

        /// commandKeys は、⌘ と一緒に押されても、ラベルの文字とみなすキー。
        /// Delete も同じ扱いにする。⌘ を押したまま打ち直すと、Finder ではファイルがゴミ箱へ入ってしまう。
        init(keyCode: UInt16, flags: CGEventFlags, commandKeys: Set<UInt16> = []) {
            if flags.isOnlyCommand, commandKeys.contains(keyCode), let character = Keys.character(for: keyCode) {
                self = .character(character, .command)
            } else if flags.isOnlyCommand, keyCode == Keys.delete {
                self = .delete
            } else if flags.hasShortcutModifier {
                self = .shortcut(keyCode: keyCode)
            } else if keyCode == Keys.escape {
                self = .escape
            } else if keyCode == Keys.delete {
                self = .delete
            } else if keyCode == Keys.space {
                self = .space
            } else if keyCode == Keys.tab {
                self = .tab
            } else if let character = Keys.character(for: keyCode) {
                self = .character(character, flags.contains(.maskShift) ? .shift : nil)
            } else {
                self = .other
            }
        }
    }

    /// キーと、打たれた時刻を渡す
    private let onKey: (Key, TimeInterval) -> Void
    private let commandKeys: Set<UInt16>
    private var tap: KeyTap?
    /// 受け取ったまま、まだ離されていないキー
    private(set) var swallowed: Set<UInt16> = []

    init?(commandKeys: Set<UInt16>, onKey: @escaping (Key, TimeInterval) -> Void) {
        self.commandKeys = commandKeys
        self.onKey = onKey
        tap = KeyTap { [weak self] in self?.handle($0, $1) }
        if tap == nil { return nil }
    }

    func stop() { tap?.stop() }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        let keyCode = event.keyCode
        if type == .keyUp { return swallowed.remove(keyCode) == nil ? event : nil }

        let key = Key(keyCode: keyCode, flags: event.flags, commandKeys: commandKeys)
        if case .shortcut = key {
            emit(key)
            return event
        }
        swallowed.insert(keyCode)
        if event.isRepeat, key != .delete { return nil }
        emit(key)
        return nil
    }

    /// 処理の中で自分が止められることがあるので、イベントを返し終えてから伝える。
    private func emit(_ key: Key) {
        let time = ProcessInfo.processInfo.systemUptime
        DispatchQueue.main.async { [onKey] in onKey(key, time) }
    }
}
