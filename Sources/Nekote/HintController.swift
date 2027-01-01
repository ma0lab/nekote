import AppKit
import Carbon
import NekoteCore
import os

/// 起動キーが押されてから、クリックするか取り消すまでの流れ。
final class HintController {
    var config = Config()
    /// ラベルを出している間か、スクロール中に、キーが打たれた
    var onKey: () -> Void = {}

    private struct Session {
        let id = UUID()
        let keys: KeyCapture
        let menuKeys: MenuKeys
        /// 部品を集め終わる前に打たれたキー
        var pending: [KeyCapture.Key] = []
        var shown: Shown?
    }

    private struct Shown {
        let overlay: Overlay
        let frames: [CGRect]
        /// スクロールする所
        let scrollArea: CGRect?
        var input: LabelInput
    }

    private var session: Session?
    /// 最後に押したラベルで開いたメニュー
    private var menuKeys: MenuKeys?
    private var scroller: Scroller?
    private var monitor: Any?
    private let queue = DispatchQueue(label: "com.ma0lab.nekote.collect", qos: .userInteractive)
    private let log = Logger(subsystem: "com.ma0lab.nekote", category: "hints")

    init() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            self?.cancel("アプリの切り替え")
            self?.menuKeys?.stop("アプリの切り替え")
            self?.scroller?.stop("アプリの切り替え")
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication { self?.wake(app) }
        }
        if let app = NSWorkspace.shared.frontmostApplication { wake(app) }
    }

    func toggle() {
        menuKeys?.stop("起動キー")
        scroller?.stop("起動キー")
        if session != nil { return cancel("起動キー") }
        guard Accessibility.isTrusted else { return Accessibility.requestPermission() }
        guard let app = NSWorkspace.shared.frontmostApplication,
              app != .current, !config.excludedApps.contains(app.bundleIdentifier ?? "") else { return }
        // パスワード欄の入力中は、キーを受け取れず、ラベルを消せなくなる
        guard !IsSecureEventInputEnabled(),
              let keys = KeyCapture(onKey: { [weak self] in
                  self?.onKey()
                  self?.handle($0)
              }) else { return NSSound.beep() }

        let pid = app.processIdentifier
        let session = Session(keys: keys, menuKeys: MenuKeys(pid: pid))
        self.session = session
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        ) { [weak self] in self?.cancel("マウス操作 \($0.type.rawValue)") }

        let started = ContinuousClock.now
        let name = app.bundleIdentifier ?? "?"
        queue.async { [weak self] in
            // 前面に来たときには、まだ許可がなかったかもしれない
            Accessibility.wake(app)
            let outcome = TargetCollector.collect(pid: pid)
            let frames = Targets.select(outcome.candidates).map { outcome.candidates[$0].frame }
            let scrollArea = Layout.scrollArea(outcome.scrollAreas, window: outcome.window)
            let collected = ContinuousClock.now
            DispatchQueue.main.async {
                guard let self, self.session?.id == session.id else { return }
                self.show(frames, scrollArea: scrollArea)
                self.log.notice("""
                    \(name, privacy: .public) visited=\(outcome.visited) candidates=\(outcome.candidates.count) targets=\(frames.count) scrolls=\(outcome.scrollAreas.count) \
                    collect=\((collected - started).milliseconds)ms total=\((ContinuousClock.now - started).milliseconds)ms \
                    limit=\(outcome.hitLimit)
                    """)
            }
        }
    }

    private func wake(_ app: NSRunningApplication) {
        guard app != .current else { return }
        queue.async { Accessibility.wake(app) }
    }

    private func show(_ collected: [CGRect], scrollArea: CGRect?) {
        let frames = Layout.arrange(collected).map { collected[$0] }
        guard !frames.isEmpty else {
            NSSound.beep()
            return cancel("部品なし")
        }
        let labels = Labels.make(count: frames.count, characters: config.characters)
        let overlay = Overlay(items: zip(labels, frames).map { .init(label: $0, frame: $1) }, style: config.label)
        session?.shown = Shown(
            overlay: overlay, frames: frames, scrollArea: scrollArea, input: LabelInput(labels: labels))
        let pending = session?.pending ?? []
        session?.pending = []
        for key in pending { handle(key) }
    }

    private func handle(_ key: KeyCapture.Key) {
        guard session != nil else { return }
        log.notice("キー: \(key.kind, privacy: .public)")
        switch key {
        case .escape: return cancel("escape")
        case .shortcut(let keyCode):
            // 起動キーそのものは、toggle() が受け取って閉じる
            if case .combination(let hotkey) = Trigger(config.hotkey), hotkey.keyCode == keyCode { return }
            return cancel("ショートカット")
        case .character, .delete, .space, .other: break
        }
        guard var shown = session?.shown else {
            session?.pending.append(key)
            return
        }
        switch key {
        case .delete: shown.input.deleteLast()
        case .space: return scroll(shown.scrollArea)
        case .character(let character, let isShifted):
            if case .matched(let index) = shown.input.type(character) {
                let frame = shown.frames[index]
                menuKeys = session?.menuKeys
                cancel("決定 \(Int(frame.width))x\(Int(frame.height))")
                menuKeys?.start()
                // ラベルの最後の文字を Shift と一緒に打ったら、右クリック
                return Mouse.click(at: CGPoint(x: frame.midX, y: frame.midY), button: isShifted ? .right : .left)
            }
        default: return
        }
        session?.shown = shown
        shown.overlay.update(typed: shown.input.typed)
    }

    private func scroll(_ area: CGRect?) {
        // 画面の外へはみ出していると、中心が見えない所になることがある
        guard let session, let area,
              let visible = Layout.visiblePart(of: area, on: NSScreen.screens.map(\.accessibilityFrame)),
              let scroller = Scroller(
                  area: visible, style: config.label, swallowed: session.keys.swallowed,
                  onKey: { [weak self] in self?.onKey() }) else { return NSSound.beep() }
        self.scroller = scroller
        cancel("スクロール")
    }

    private func cancel(_ reason: String) {
        guard let session else { return }
        log.notice("閉じた: \(reason, privacy: .public)")
        self.session = nil
        session.keys.stop()
        session.shown?.overlay.close()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

private extension Duration {
    var milliseconds: Int { Int(self / .milliseconds(1)) }
}

private extension KeyCapture.Key {
    /// 記録用。打った文字は含めない。
    var kind: String {
        switch self {
        case .character: "文字"
        case .delete: "delete"
        case .escape: "escape"
        case .space: "space"
        case .other: "その他"
        case .shortcut: "修飾キーつき"
        }
    }
}
