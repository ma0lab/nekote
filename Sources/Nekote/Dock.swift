import AppKit
import ApplicationServices
import NekoteCore
import os

/// Dock。自動で隠れていれば、ポインタを画面の端へ動かして出す。
final class Dock {
    /// Dock が出るまで待つ時間（秒）。出るまでの時間を長くする設定もあるので、待ち続けない。
    private static let showLimit: TimeInterval = 1
    /// 1回の返事を待つ時間（秒）
    private static let replyLimit: Float = 0.3

    /// アイコンの一覧
    let list: AXUIElement
    /// 隠れていたときだけある、ポインタの行き先と、元の位置
    private let move: (edge: CGPoint, home: CGPoint)?
    private let screens: [CGRect]
    private let isClosed = OSAllocatedUnfairLock(initialState: false)

    init?() {
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first
        else { return nil }
        let app = AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(app, Self.replyLimit)
        // 待つ時間は、設定した部品にしか効かない
        guard let list = app.children.first(where: {
            AXUIElementSetMessagingTimeout($0, Self.replyLimit)
            return $0.role == kAXListRole
        }) else { return nil }
        let screens = NSScreen.screens.map(\.accessibilityFrame)
        self.list = list
        self.screens = screens
        move = list.frame.flatMap { Layout.dockEdge(for: $0, on: screens) }.map { ($0, Self.pointer) }
        if let move { Mouse.move(to: move.edge) }
    }

    /// 出て、動きが止まるまで待つ。
    func waitUntilShown() {
        guard move != nil else { return }
        let deadline = Date().addingTimeInterval(Self.showLimit)
        var watch = DockWatch(screens: screens)
        repeat {
            if let frame = list.frame {
                if watch.saw(frame) { return }
                // フルスクリーンのアプリの前では、端へ動かし続けないと出ない
                if !Layout.isMostlyVisible(frame, on: screens) { pushEdge() }
            }
            Thread.sleep(forTimeInterval: 0.03)
        } while Date() < deadline && !isClosed.withLock { $0 }
    }

    /// 閉じて元の位置へ戻したあとに送ると、ポインタが端に残るので、ロックの中で確かめて送る。
    private func pushEdge() {
        isClosed.withLock {
            guard !$0, let move, isPointerUntouched else { return }
            Mouse.move(to: move.edge)
        }
    }

    /// ポインタを戻す。ユーザーが動かしていたら、そのままにする。
    func close() {
        isClosed.withLock {
            $0 = true
            guard let move, isPointerUntouched else { return }
            Mouse.move(to: move.home)
        }
    }

    /// ユーザーがポインタを動かしていない。端へ動かした直後は、まだ元の位置にいることがある。
    private var isPointerUntouched: Bool {
        guard let move else { return false }
        let pointer = Self.pointer
        return pointer.isNear(move.edge) || pointer.isNear(move.home)
    }

    private static var pointer: CGPoint { CGEvent(source: nil)?.location ?? .zero }
}

private extension CGPoint {
    func isNear(_ other: CGPoint) -> Bool { abs(x - other.x) < 2 && abs(y - other.y) < 2 }
}
