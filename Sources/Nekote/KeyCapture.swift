import AppKit
import NekoteCore

/// ラベルを出している間だけ、キー入力を横取りする。
final class KeyCapture {
    enum Key: Equatable {
        case character(Character, isShifted: Bool)
        case delete, escape, space, tab, other
        /// ⌘ などと一緒に押されたキー。横取りせず、そのまま通す。
        case shortcut(keyCode: UInt16)

        init(keyCode: UInt16, flags: CGEventFlags) {
            if flags.hasShortcutModifier {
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
                self = .character(character, isShifted: flags.contains(.maskShift))
            } else {
                self = .other
            }
        }
    }

    /// キーと、打たれた時刻を渡す
    private let onKey: (Key, TimeInterval) -> Void
    private var tap: KeyTap?
    /// 受け取ったまま、まだ離されていないキー
    private(set) var swallowed: Set<UInt16> = []

    init?(onKey: @escaping (Key, TimeInterval) -> Void) {
        self.onKey = onKey
        tap = KeyTap { [weak self] in self?.handle($0, $1) }
        if tap == nil { return nil }
    }

    func stop() { tap?.stop() }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        let keyCode = event.keyCode
        if type == .keyUp { return swallowed.remove(keyCode) == nil ? event : nil }

        let key = Key(keyCode: keyCode, flags: event.flags)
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
