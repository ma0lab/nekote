import AppKit
import NekoteCore

/// どのアプリが前面でも、修飾キーの2回押しに気づく。キーは横取りしない。
final class DoubleTapMonitor {
    private let key: ModifierKey
    private let onDoubleTap: () -> Void
    private var tap = DoubleTap()
    private var monitor: Any?

    init(key: ModifierKey, onDoubleTap: @escaping () -> Void) {
        self.key = key
        self.onDoubleTap = onDoubleTap
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] in self?.handle($0) }
    }

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    /// 横取りされたキーには気づけないので、受け取った側から知らせてもらう。
    func reset() { tap.reset() }

    private func handle(_ event: NSEvent) {
        guard event.type == .flagsChanged, event.keyCode == key.keyCode else { return tap.reset() }
        let held = Hotkey.Modifiers(event.modifierFlags)
        if held == key.modifier {
            tap.press(at: event.timestamp)
        } else if !held.isEmpty {
            tap.reset()
        } else if tap.release(at: event.timestamp) {
            onDoubleTap()
        }
    }
}

extension Hotkey.Modifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.command) { insert(.command) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.control) { insert(.control) }
    }
}
