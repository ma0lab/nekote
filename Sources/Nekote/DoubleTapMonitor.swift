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

    private func handle(_ event: NSEvent) {
        guard event.type == .flagsChanged, event.keyCode == key.keyCode else { return tap.reset() }
        let held = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if held == flag {
            tap.press(at: event.timestamp)
        } else if !held.isEmpty {
            tap.reset()
        } else if tap.release(at: event.timestamp) {
            onDoubleTap()
        }
    }

    private var flag: NSEvent.ModifierFlags {
        switch key.modifier {
        case .command: .command
        case .shift: .shift
        case .option: .option
        default: .control
        }
    }
}
