import AppKit
import ApplicationServices

/// メニューバーの右側に並ぶアイコン。アプリが1つずつ、自分の分を持っている。
enum MenuBarExtras {
    /// 1つのアプリの返事を待つ時間（秒）
    static let replyLimit: Float = 0.3

    /// 画面に何も出さないアプリは、アイコンを持たない。
    static func owners() -> [pid_t] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy != .prohibited }.map(\.processIdentifier)
    }

    /// 数十個のアプリに聞くので、並べて聞く。
    static func find(in owners: [pid_t]) -> [AXUIElement] {
        var bars = [AXUIElement?](repeating: nil, count: owners.count)
        bars.withUnsafeMutableBufferPointer { buffer in
            nonisolated(unsafe) let bars = buffer
            DispatchQueue.concurrentPerform(iterations: owners.count) { index in
                let app = AXUIElementCreateApplication(owners[index])
                AXUIElementSetMessagingTimeout(app, replyLimit)
                guard let bar = app.element(kAXExtrasMenuBarAttribute) else { return }
                AXUIElementSetMessagingTimeout(bar, replyLimit)
                bars[index] = bar
            }
        }
        return bars.compactMap { $0 }
    }
}
