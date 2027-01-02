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
        let app: NSRunningApplication
        /// 前面のアプリではなく、Dock とメニューバーの右側にラベルを出す
        let isSystem: Bool
        let dock: Dock?
        /// 部品と名前を読むキュー
        let queue: DispatchQueue
        let keys: KeyCapture
        /// 開いたメニューを見守るもの。メニューの持ち主ごとにある。
        var menuKeys: [pid_t: MenuKeys] = [:]
        /// 部品か名前がそろう前に打たれて、あとで処理するキー
        var pending: [(key: KeyCapture.Key, time: TimeInterval)] = []
        var shown: Shown?
        /// 続けて押すモード。決定しても終わらず、次のラベルを出す。
        var isRepeating = false
        /// 続けて押すモードで、2回目からのラベルを出すときだけある
        var watch: ScreenWatch?
        /// 最後に見たときに、文字を打てる状態だった入力欄
        var focusedInput: AXUIElement?
        /// 押す前に、文字を打てる状態だった入力欄
        var inputBeforePress: AXUIElement?
        /// 名前で探している間だけある
        var search: Search?
    }

    private struct Search {
        let overlay: SearchOverlay
        var input = SearchInput()
        /// 探すのをやめたら true にする。名前を読み続けると、次のラベルを待たせる。
        let isCancelled = OSAllocatedUnfairLock(initialState: false)

        func close() {
            isCancelled.withLock { $0 = true }
            overlay.close()
        }
    }

    private struct Shown {
        let overlay: Overlay
        let targets: [Target]
        /// 見つかったままの、スクロールできる所
        let scrollAreas: [CGRect]
        let window: CGRect?
        var input: LabelInput
    }

    private struct Target {
        let frame: CGRect
        let isInput: Bool
        let element: AXUIElement
        /// 押して開くメニューの持ち主
        let menuOwner: pid_t
        var isInDock = false
    }

    private var session: Session?
    /// 最後に押したラベルで開いたメニュー
    private var menuKeys: MenuKeys?
    private var scroller: Scroller?
    private var monitor: Any?
    /// 予約した収集
    private var collection: DispatchWorkItem?
    private let queue = DispatchQueue(label: "com.ma0lab.nekote.collect", qos: .userInteractive)
    /// Dock とメニューバーの右側を読むキュー。分けないと、取り消した前面のアプリの収集が終わるのを待つ。
    private let systemQueue = DispatchQueue(label: "com.ma0lab.nekote.collect.system", qos: .userInteractive)
    private let log = Logger(subsystem: "com.ma0lab.nekote", category: "hints")

    init() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            self?.cancel("アプリの切り替え")
            self?.menuKeys?.appSwitched()
            self?.scroller?.stop("アプリの切り替え")
            if let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication { self?.wake(app) }
        }
        if let app = NSWorkspace.shared.frontmostApplication { wake(app) }
    }

    /// 起動キーが押されるたびに、前面のアプリ、Dock とメニューバーの右側、表示なし、の順に移る。
    func toggle() {
        menuKeys?.stop("起動キー")
        scroller?.stop("起動キー")
        if let session {
            cancel("起動キー")
            if session.isSystem { return }
            begin(isSystem: true)
            return collect()
        }
        guard Accessibility.isTrusted else { return Accessibility.requestPermission() }
        begin()
        collect()
    }

    private func begin(isSystem: Bool = false) {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app != .current, !config.excludedApps.contains(app.bundleIdentifier ?? "") else { return }
        // パスワード欄の入力中は、キーを受け取れず、ラベルを消せなくなる
        guard !IsSecureEventInputEnabled(),
              let keys = KeyCapture(commandKeys: config.commandClickKeys, onKey: { [weak self] in
                  self?.onKey()
                  self?.handle($0, at: $1)
              }) else { return NSSound.beep() }

        session = Session(
            app: app, isSystem: isSystem, dock: isSystem ? Dock() : nil,
            queue: isSystem ? systemQueue : queue, keys: keys)
        if !isSystem { prepareMenuKeys(for: [app.processIdentifier]) }
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        ) { [weak self] in
            // 前のラベルで送ったクリックが、遅れて届く
            if !Mouse.isOwn($0.cgEvent) { self?.cancel("マウス操作 \($0.type.rawValue)") }
        }
    }

    /// 知らせを受け取る登録に時間がかかるので、押す前に済ませておく。
    private func prepareMenuKeys(for owners: Set<pid_t>) {
        let dock = session?.dock?.list.pid
        for pid in owners {
            // Dock のアイコンのメニューは、別のアプリが出す
            session?.menuKeys[pid] = MenuKeys(pid: pid, windowOwner: pid == dock ? "com.apple.dock.helper" : nil)
        }
    }

    /// 続けて押すモードの、次のラベルを出す。focusedInput は、押す前に文字を打てる状態だった入力欄。
    private func beginNext(focusedInput: AXUIElement?) {
        begin()
        let watch = ScreenWatch(at: ProcessInfo.processInfo.systemUptime)
        session?.isRepeating = true
        session?.focusedInput = focusedInput
        session?.inputBeforePress = focusedInput
        session?.watch = watch
        collect(after: watch.interval)
    }

    private func collect(after delay: TimeInterval = 0) {
        guard let session else { return }
        let id = session.id, app = session.app
        let name = session.isSystem ? "Dock とメニューバー" : app.bundleIdentifier ?? "?"
        let find = session.isSystem ? Self.findInSystem(session.dock) : { Self.find(in: app) }
        let collection = DispatchWorkItem { [weak self] in
            let started = ContinuousClock.now
            let (targets, outcome) = find()
            let collected = ContinuousClock.now
            DispatchQueue.main.async {
                guard let self, self.session?.id == id else { return }
                guard self.receive(targets, outcome) else { return }
                self.log.notice("""
                    \(name, privacy: .public) visited=\(outcome.visited) candidates=\(outcome.candidates.count) targets=\(targets.count) scrolls=\(outcome.scrollAreas.count) \
                    collect=\((collected - started).milliseconds)ms total=\((ContinuousClock.now - started).milliseconds)ms \
                    limit=\(outcome.hitLimit)
                    """)
            }
        }
        self.collection = collection
        session.queue.asyncAfter(deadline: .now() + delay, execute: collection)
    }

    private static func find(in app: NSRunningApplication) -> ([Target], TargetCollector.Outcome) {
        // 前面に来たときには、まだ許可がなかったかもしれない
        Accessibility.wake(app)
        let outcome = TargetCollector.collect(pid: app.processIdentifier)
        let targets = Targets.select(outcome.candidates).map { index in
            let candidate = outcome.candidates[index]
            return Target(
                frame: candidate.frame, isInput: candidate.kind == .input, element: outcome.elements[index],
                menuOwner: app.processIdentifier)
        }
        return (targets, outcome)
    }

    /// Dock と、メニューバーの右側から集める処理を返す。
    private static func findInSystem(_ dock: Dock?) -> () -> ([Target], TargetCollector.Outcome) {
        let owners = MenuBarExtras.owners()
        let screens = NSScreen.screens.map(\.accessibilityFrame)
        let area = screens.reduce(CGRect.null) { $0.union($1) }
        return {
            let bars = MenuBarExtras.find(in: owners)
            dock?.waitUntilShown()
            // 遅いアプリに時間を使い切られても、Dock は読めるように、先にする
            let outcome = TargetCollector.collect(
                in: [dock?.list].compactMap { $0 } + bars, area: area, replyLimit: MenuBarExtras.replyLimit)
            // 大きさの違う画面が並ぶと、area の中に、どの画面にも見えない所ができる
            let visible = Targets.select(outcome.candidates).filter {
                Layout.isMostlyVisible(outcome.candidates[$0].frame, on: screens)
            }
            let targets = visible.map { index in
                let element = outcome.elements[index]
                return Target(
                    frame: outcome.candidates[index].frame, isInput: false, element: element,
                    menuOwner: element.pid, isInDock: element.pid == dock?.list.pid)
            }
            return (targets, outcome)
        }
    }

    /// 集めた部品を受け取る。ラベルを出したときに true を返す。
    private func receive(_ targets: [Target], _ outcome: TargetCollector.Outcome) -> Bool {
        guard let session else { return false }
        guard var watch = session.watch else {
            self.session?.focusedInput = outcome.focusedInput
            show(targets, outcome)
            return true
        }
        let isTyping = session.shown?.input.typed.isEmpty == false || session.search != nil
        if !isTyping {
            if let input = outcome.focusedInput, input != session.focusedInput, input != session.inputBeforePress {
                cancel("入力欄に移った")
                return false
            }
            self.session?.focusedInput = outcome.focusedInput
        }
        let next = watch.saw(
            targets.map(\.frame), isTyping: isTyping, at: ProcessInfo.processInfo.systemUptime)
        self.session?.watch = watch
        switch next {
        case .wait, .keep: break
        case .hide:
            session.shown?.overlay.close()
            self.session?.shown = nil
        case .show:
            show(targets, outcome)
        case .end: return false
        }
        collect(after: watch.interval)
        return next == .show
    }

    private func wake(_ app: NSRunningApplication) {
        guard app != .current else { return }
        queue.async { Accessibility.wake(app) }
    }

    private func show(_ collected: [Target], _ outcome: TargetCollector.Outcome) {
        let targets = Layout.arrange(collected.map(\.frame)).map { collected[$0] }
        guard !targets.isEmpty else {
            NSSound.beep()
            return cancel("部品なし")
        }
        if session?.isSystem == true { prepareMenuKeys(for: Set(targets.map(\.menuOwner))) }
        let labels = Labels.make(count: targets.count, characters: config.characters)
        let overlay = Overlay(
            items: zip(labels, targets).map { .init(label: $0, frame: $1.frame) }, style: config.label,
            isInverted: session?.isRepeating == true)
        session?.shown = Shown(
            overlay: overlay, targets: targets, scrollAreas: outcome.scrollAreas, window: outcome.window,
            input: LabelInput(labels: labels))
        replay()
    }

    /// 待っている間に打たれたキーを、打たれた順に処理する。
    private func replay() {
        let pending = session?.pending ?? []
        session?.pending = []
        for (key, time) in pending { handle(key, at: time) }
    }

    /// time は、キーが打たれた時刻
    private func handle(_ key: KeyCapture.Key, at time: TimeInterval) {
        // 次のラベルが出ていても、間隔の内なら、前の場所の2回目とみなす
        if menuKeys?.takeSecondPress(key, at: time) == true { return }
        guard session != nil else { return }
        log.notice("キー: \(key.kind, privacy: .public)")
        switch key {
        case .escape: return cancel("escape")
        case .shortcut(let keyCode):
            // 起動キーそのものは、toggle() が受け取る
            if case .combination(let hotkey) = Trigger(config.hotkey), hotkey.keyCode == keyCode { return }
            return cancel("ショートカット")
        case .character, .enter, .delete, .repeatedDelete, .space, .tab, .other: break
        }
        if session?.search != nil { return search(key, at: time) }
        guard var shown = session?.shown else {
            let isSearchKey = isSearchKey(key)
            // ラベルが出る前に続けて ⌘Return を打っても、アプリに届かないように
            if isSearchKey { session?.keys.commandKeys = Keys.returns }
            // 2回目からは、まだ見ていないラベルを押さないように、探し始めるまでの文字は捨てる
            if session?.watch == nil || isSearchKey || session?.pending.isEmpty == false {
                session?.pending.append((key, time))
            }
            return
        }
        switch key {
        case .delete, .repeatedDelete: shown.input.deleteLast()
        case .space: return scroll(Layout.scrollAreas(shown.scrollAreas, window: shown.window))
        case .character where isSearchKey(key): return beginSearch()
        case .character(let character, let modifier):
            if case .matched(let index) = shown.input.type(character) {
                return press(shown.targets[index], modifier: modifier, key: key, at: time)
            }
        case .tab:
            // Dock とメニューバーでは、押すと別のアプリに移るので、続けて押せない
            if session?.isSystem == true { return NSSound.beep() }
            session?.isRepeating.toggle()
        default: return
        }
        session?.shown = shown
        shown.overlay.update(typed: shown.input.typed, isInverted: session?.isRepeating == true)
    }

    private func isSearchKey(_ key: KeyCapture.Key) -> Bool {
        key == .character("/", nil) && !config.characters.contains("/")
    }

    /// 名前で探し始める。名前は、ここで初めて読む。
    private func beginSearch() {
        guard let session, let shown = session.shown else { return }
        let targets = shown.targets.map { (element: $0.element, isInput: $0.isInput) }
        shown.overlay.close()
        session.keys.commandKeys = Keys.returns
        let search = Search(overlay: SearchOverlay(
            targets: shown.targets.map(\.frame), window: session.isSystem ? Self.systemSearchArea : shown.window,
            style: config.label))
        self.session?.search = search
        let isCancelled = { [flag = search.isCancelled] in flag.withLock { $0 } }
        // アプリが1つ固まっていても、ほかのアプリの名前は読めるように
        let replyLimit: TimeInterval = session.isSystem ? TimeInterval(MenuBarExtras.replyLimit) : .infinity
        session.queue.async { [weak self] in
            guard !isCancelled() else { return }
            let started = ContinuousClock.now
            let names = NameReader.read(targets, replyLimit: replyLimit, isCancelled: isCancelled)
            guard !isCancelled() else { return }
            let found = NameSearch(names: names)
            let elapsed = ContinuousClock.now - started
            DispatchQueue.main.async {
                guard let self, !isCancelled() else { return }
                self.log.notice("""
                    名前 \(names.count { !$0.isEmpty })/\(names.count) \(elapsed.milliseconds)ms
                    """)
                self.session?.search?.input.names = found
                self.drawSearch()
                self.replay()
            }
        }
    }

    /// 名前を打つ欄が、Dock やメニューバーに重ならない範囲
    private static var systemSearchArea: CGRect? {
        (NSScreen.screens.first?.accessibilityFrame).map { $0.insetBy(dx: 0, dy: $0.height / 4) }
    }

    private func search(_ key: KeyCapture.Key, at time: TimeInterval) {
        guard let session, var input = session.search?.input, let shown = session.shown else { return }
        let needsNames = switch key {
        case .enter, .tab: true
        default: false
        }
        // 待たせているキーがあれば、打たれた順を守るために、続くキーも待たせる
        if input.names == nil, needsNames || !session.pending.isEmpty {
            self.session?.pending.append((key, time))
            return
        }
        switch key {
        case .character(let character, let modifier) where modifier != .command: input.type(character)
        case .space: input.type(" ")
        case .delete:
            if input.typed.isEmpty { return endSearch() }
            input.deleteLast()
        // 長押しで全部消しても、ラベルには戻らない
        case .repeatedDelete: input.deleteLast()
        case .tab: input.selectNext()
        case .enter(let modifier):
            guard let target = input.target else { return NSSound.beep() }
            return press(shown.targets[target], modifier: modifier, key: key, at: time)
        default: return
        }
        self.session?.search?.input = input
        drawSearch()
    }

    private func drawSearch() {
        guard let search = session?.search, let shown = session?.shown else { return }
        let input = search.input
        search.overlay.update(.init(
            typed: input.typed, isReady: input.names != nil, frames: input.matches.map { shown.targets[$0].frame },
            selected: input.selected))
    }

    /// ラベルに戻る。
    private func endSearch() {
        session?.search?.close()
        session?.search = nil
        session?.keys.commandKeys = config.commandClickKeys
        guard var shown = session?.shown else { return }
        shown.input = LabelInput(labels: shown.input.labels)
        session?.shown = shown
        shown.overlay.update(typed: "", isInverted: session?.isRepeating == true)
        shown.overlay.show()
    }

    /// key は、決め手になったキー。modifier と time は、それと一緒に押されていたキーと、打たれた時刻。
    private func press(_ target: Target, modifier: KeyCapture.Modifier?, key: KeyCapture.Key, at time: TimeInterval) {
        guard let session else { return }
        let frame = target.frame, focusedInput = session.focusedInput
        let button: CGMouseButton = modifier == .shift ? .right : .left
        menuKeys?.stop("次のラベル")
        menuKeys = session.menuKeys[target.menuOwner]
        cancel("決定 \(Int(frame.width))x\(Int(frame.height))")
        // 入力欄を押したら、続けて文字を打てるように、モードを終える
        let continues = session.isRepeating && !(target.isInput && button == .left)
        if continues { menuKeys?.onOpen = { [weak self] in self?.pauseForMenu() } }
        menuKeys?.start()
        if target.isInDock {
            pressInDock(target.element, showsMenu: modifier == .shift)
            // 2回目を、次に前面に来るアプリに届けない
            menuKeys?.waitForSecondPress(of: key, at: time, survivesSwitch: true) {}
            return
        }
        let point = CGPoint(x: frame.midX, y: frame.midY)
        Mouse.click(at: point, button: button, flags: modifier == .command ? .maskCommand : [])
        // 入力欄では、続けて打った文字をそのまま入れる
        if modifier == nil, !target.isInput {
            menuKeys?.waitForSecondPress(of: key, at: time) { [weak self] in
                self?.log.notice("ダブルクリック")
                Mouse.click(at: point, button: .left, count: 2)
                // 画面が変わるので、次のラベルを待ち直す
                guard let self, self.session?.isRepeating == true else { return }
                self.cancel("ダブルクリック")
                self.beginNext(focusedInput: focusedInput)
            }
        }
        if continues { beginNext(focusedInput: focusedInput) }
    }

    /// Dock は、ポインタを外すと隠れ、乗せるとアイコンが動くので、クリックを使わずに押す。
    private func pressInDock(_ item: AXUIElement, showsMenu: Bool) {
        DispatchQueue.global(qos: .userInteractive).async {
            AXUIElementSetMessagingTimeout(item, 1)
            AXUIElementPerformAction(item, (showsMenu ? kAXShowMenuAction : kAXPressAction) as CFString)
        }
    }

    /// メニューが開いている間は、キーをメニューに任せる。閉じたら、ラベルに戻る。
    private func pauseForMenu() {
        guard let session else { return }
        let isRepeating = session.isRepeating
        // メニューが開きかけていると、フォーカスがメニューに移っている
        let focusedInput = session.focusedInput ?? session.inputBeforePress
        let opened = ProcessInfo.processInfo.systemUptime
        // モードをやめたあとに遅れて開いても、ラベルを残すと、メニューのキーを横取りする
        cancel("メニュー")
        guard isRepeating else { return }
        menuKeys?.onClose = { [weak self] in
            // マウスで操作したら、モードを終える
            let elapsed = ProcessInfo.processInfo.systemUptime - opened
            let isClicked = [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown].contains {
                CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) < elapsed
            }
            if !isClicked { self?.beginNext(focusedInput: focusedInput) }
        }
    }

    private func scroll(_ areas: [CGRect]) {
        // 画面の外へはみ出していると、中心が見えない所になることがある
        let visible = Layout.visibleParts(of: areas, on: NSScreen.screens.map(\.accessibilityFrame))
        guard let session, !visible.isEmpty,
              let scroller = Scroller(
                  areas: visible, style: config.label, swallowed: session.keys.swallowed,
                  onKey: { [weak self] in self?.onKey() }) else { return NSSound.beep() }
        self.scroller = scroller
        cancel("スクロール")
    }

    private func cancel(_ reason: String) {
        guard let session else { return }
        log.notice("閉じた: \(reason, privacy: .public)")
        self.session = nil
        // 残すと、次のラベルを待たせる
        collection?.cancel()
        collection = nil
        // 離したことだけが、アプリに届くのを防ぐ
        menuKeys?.swallow(session.keys.swallowed)
        session.keys.stop()
        session.shown?.overlay.close()
        session.search?.close()
        session.dock?.close()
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
        case .enter: "return"
        case .delete, .repeatedDelete: "delete"
        case .escape: "escape"
        case .space: "space"
        case .tab: "tab"
        case .other: "その他"
        case .shortcut: "修飾キーつき"
        }
    }
}
