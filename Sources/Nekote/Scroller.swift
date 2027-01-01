import AppKit
import Carbon
import NekoteCore
import os

/// 取り消すまで、WASD でスクロールする。Tab で、次の場所に移る。
final class Scroller {
    private static let interval: TimeInterval = 1 / 60
    /// 動きが止まっていたあとに、まとめて進める時間の上限（秒）
    private static let longestStep: TimeInterval = 0.1

    private let areas: [CGRect]
    private let style: Config.Label
    private let onKey: () -> Void
    /// 今スクロールしている場所
    private var index = 0
    private var overlay: Overlay?
    private var frame: AreaFrame?
    private var tap: KeyTap?
    private var filter: ScrollKeyFilter
    private var motion = ScrollMotion()
    private var timer: Timer?
    private var lastTick: TimeInterval = 0
    private var monitor: Any?
    private let log = Logger(subsystem: "com.ma0lab.nekote", category: "scroll")

    /// Shift を押しながらのときに動く距離
    private var leap: CGSize { CGSize(width: areas[index].width / 2, height: areas[index].height / 2) }

    /// areas は、移っていく順に並べた場所。1つ以上あること。swallowed は、始める前に受け取って、まだ離されていないキー。離したことだけがアプリに届くのを防ぐ。
    init?(areas: [CGRect], style: Config.Label, swallowed: Set<UInt16>, onKey: @escaping () -> Void) {
        self.areas = areas
        self.style = style
        self.onKey = onKey
        filter = ScrollKeyFilter(swallowed: swallowed)
        tap = KeyTap { [weak self] in
            guard let self else { return $1 }
            return self.handle($0, $1)
        }
        guard tap != nil else { return nil }
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in self?.stop("クリック") }
        enter()
    }

    private func enter() {
        let area = areas[index]
        overlay?.close()
        frame?.close()
        frame = AreaFrame(area: area, style: style)
        overlay = Overlay(items: [.init(label: "WASD", frame: area)], style: style)
        // スクロールは、ポインタの下にある所に効く
        Mouse.move(to: CGPoint(x: area.midX, y: area.midY))
        log.notice("場所 \(self.index + 1)/\(self.areas.count) \(Int(area.width))x\(Int(area.height))")
    }

    private func enterNext() {
        // 前の場所で動ききっていない分を、次の場所に持ち込まない
        motion = ScrollMotion()
        index = (index + 1) % areas.count
        enter()
    }

    /// 押したままのキーがあれば、続きがアプリに届かないように、離されるまで受け取り続ける。
    func stop(_ reason: String) {
        guard !filter.isStopped else { return }
        filter.stop()
        timer?.invalidate()
        timer = nil
        overlay?.close()
        overlay = nil
        frame?.close()
        frame = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        removeTapIfFinished()
        log.notice("終わった: \(reason, privacy: .public)")
    }

    /// キーを受け取っている途中で tap を壊さないように、あとで外す。
    private func removeTapIfFinished() {
        guard filter.isFinished else { return }
        DispatchQueue.main.async { [weak self] in self?.tap = nil }
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        let keyCode = event.keyCode
        let action: ScrollKeyFilter.Action
        if type == .keyUp {
            action = filter.release(keyCode)
            motion.release(keyCode)
        } else {
            action = filter.press(keyCode, isRepeat: event.isRepeat, hasModifier: event.flags.hasShortcutModifier)
        }
        removeTapIfFinished()

        switch action {
        case .pass: return event
        case .drop: return nil
        case .shortcut:
            DispatchQueue.main.async { [weak self] in self?.stop("ショートカット") }
            return event
        case .take(let isNew):
            if isNew { DispatchQueue.main.async { [onKey] in onKey() } }
            if isNew, keyCode == Keys.escape {
                DispatchQueue.main.async { [weak self] in self?.stop("escape") }
            } else if isNew, keyCode == Keys.tab {
                enterNext()
            } else {
                press(event)
            }
            return nil
        }
    }

    private func press(_ event: CGEvent) {
        motion.press(event.keyCode, isRepeat: event.isRepeat, leap: event.flags.contains(.maskShift) ? leap : nil)
        guard motion.isMoving else { return }
        frame?.close()
        frame = nil
        guard timer == nil else { return }
        lastTick = ProcessInfo.processInfo.systemUptime - Self.interval
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        tick()
    }

    private func tick() {
        // パスワード欄に移ると、キーを離したことが分からず、動き続けてしまう
        if IsSecureEventInputEnabled() { return stop("パスワード欄") }
        let now = ProcessInfo.processInfo.systemUptime
        let (x, y) = motion.advance(by: min(now - lastTick, Self.longestStep))
        lastTick = now
        if x != 0 || y != 0 { Mouse.scroll(x: x, y: y) }
        if !motion.isMoving {
            timer?.invalidate()
            timer = nil
        }
    }
}
