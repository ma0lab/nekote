import AppKit
import NekoteCore

/// ラベルを出している間だけ、キー入力を横取りする。
final class KeyCapture {
    enum Modifier { case shift, command }

    enum Key: Equatable {
        case character(Character, Modifier?)
        case enter(Modifier?)
        case delete, escape, space, tab, other
        /// Delete の長押しの繰り返し。ほかのキーの繰り返しは、伝えない。
        case repeatedDelete
        /// ⌘ などと一緒に押されたキー。横取りせず、そのまま通す。
        case shortcut(keyCode: UInt16)

        /// commandKeys は、⌘ と一緒に押されても受け取るキー。文字と return だけを選べる。
        /// Delete は、いつも受け取る。⌘ を押したまま打ち直すと、Finder ではファイルがゴミ箱へ入ってしまう。
        init(keyCode: UInt16, flags: CGEventFlags, commandKeys: Set<UInt16> = []) {
            if flags.isOnlyCommand, commandKeys.contains(keyCode), let character = Self.character(for: keyCode) {
                self = .character(character, .command)
            } else if flags.isOnlyCommand, commandKeys.contains(keyCode), Keys.returns.contains(keyCode) {
                self = .enter(.command)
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
            } else if Keys.returns.contains(keyCode) {
                self = .enter(flags.contains(.maskShift) ? .shift : nil)
            } else if keyCode == Keys.tab {
                self = .tab
            } else if let character = Self.character(for: keyCode) {
                self = .character(character, flags.contains(.maskShift) ? .shift : nil)
            } else {
                self = .other
            }
        }

        /// Keys に入れると、起動キーにも使えてしまうので、ここで読み替える。
        private static func character(for keyCode: UInt16) -> Character? {
            keyCode == Keys.keypadSlash ? "/" : Keys.character(for: keyCode)
        }
    }

    /// キーと、打たれた時刻を渡す
    private let onKey: (Key, TimeInterval) -> Void
    /// ⌘ と一緒に押されても、アプリに通さずに受け取るキー
    var commandKeys: Set<UInt16>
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
        if !event.isRepeat {
            emit(key)
        } else if key == .delete {
            emit(.repeatedDelete)
        }
        return nil
    }

    /// 処理の中で自分が止められることがあるので、イベントを返し終えてから伝える。
    private func emit(_ key: Key) {
        let time = ProcessInfo.processInfo.systemUptime
        DispatchQueue.main.async { [onKey] in onKey(key, time) }
    }
}
