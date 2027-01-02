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
        /// パレットを出している間だけある
        var search: Search?
    }

    private struct Search {
        let overlay: PaletteOverlay
        var input = SearchInput()
        /// ⌘ だけを押している。その間は、一覧の行と部品に、数字を出す。
        var isHoldingCommand = false
        var commandMonitor: Any?
        /// 部品の名前
        var names: [String] = []
        var apps: [InstalledApp] = []
        var commands: [MenuCommand] = []
        /// 探すのをやめたら true にする。名前を読み続けると、次のラベルを待たせる。
        let isCancelled = OSAllocatedUnfairLock(initialState: false)

        func close() {
            isCancelled.withLock { $0 = true }
            if let commandMonitor { NSEvent.removeMonitor(commandMonitor) }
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

    /// パレットで、1つの種類を出す行の数
    private static let rowLimit = 4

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
              let keys = KeyCapture(commandKeys: config.commandKeys, onKey: { [weak self] in
                  self?.onKey()
                  self?.handle($0, at: $1)
              }) else { return NSSound.beep() }

        session = Session(
            app: app, isSystem: isSystem, dock: isSystem ? Dock() : nil,
            queue: isSystem ? systemQueue : queue, keys: keys)
        prepareMenuKeys(for: [app.processIdentifier])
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
    /// key は、前のラベルの決め手になったキー。
    private func beginNext(focusedInput: AXUIElement?, after key: KeyCapture.Key? = nil) {
        begin()
        if let key { takeSecondPress(of: key) }
        let watch = ScreenWatch(at: ProcessInfo.processInfo.systemUptime)
        session?.isRepeating = true
        session?.focusedInput = focusedInput
        session?.inputBeforePress = focusedInput
        session?.watch = watch
        collect(after: watch.interval)
    }

    /// ⌘ と一緒に打たれたキーの2回目が、ショートカットとしてアプリに届かないように、ダブルクリックの間隔だけ受け取る。
    private func takeSecondPress(of key: KeyCapture.Key) {
        guard let keys = session?.keys else { return }
        let usual = keys.commandKeys, widened = usual.union(key.commandKeyCodes)
        guard widened != usual else { return }
        keys.commandKeys = widened
        DispatchQueue.main.asyncAfter(deadline: .now() + NSEvent.doubleClickInterval) { [weak keys] in
            // その間にパレットを開いていれば、パレット用のキーを残す
            if let keys, keys.commandKeys == widened { keys.commandKeys = usual }
        }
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
        // 部品がなくても、アプリと操作は探せる
        guard !targets.isEmpty || session?.pending.first.map({ isSearchKey($0.key) }) == true else {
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
        case .character, .enter, .delete, .repeatedDelete, .space, .tab, .up, .down, .other: break
        }
        if session?.search != nil { return search(key, at: time) }
        guard var shown = session?.shown else {
            let isSearchKey = isSearchKey(key)
            // ラベルが出る前に続けて打っても、アプリに届かないように
            if isSearchKey { takeCommandKeys(after: key) }
            // 2回目からは、まだ見ていないラベルを押さないように、探し始めるまでの文字は捨てる
            if session?.watch == nil || isSearchKey || session?.pending.isEmpty == false {
                session?.pending.append((key, time))
            }
            return
        }
        switch key {
        case .delete, .repeatedDelete: shown.input.deleteLast()
        case .space: return scroll(Layout.scrollAreas(shown.scrollAreas, window: shown.window))
        case .character where isSearchKey(key): return beginSearch(with: key)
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
        [.character("/", nil), .character("/", .command)].contains(key) && !config.characters.contains("/")
    }

    /// パレットを出している間に、⌘ と一緒に受け取るキーを決める。key は、パレットを開くキーか、そのあとに ⌘ なしで打たれた文字。
    private func takeCommandKeys(after key: KeyCapture.Key) {
        guard case .character(_, let modifier) = key else { return }
        session?.keys.commandKeys = config.paletteKeys(isHoldingCommand: modifier == .command)
    }

    /// パレットを出す。key は、そのために打たれたキー。探すものは、ここで初めて読む。
    private func beginSearch(with key: KeyCapture.Key) {
        guard let session, let shown = session.shown else { return }
        let targets = shown.targets.map { (element: $0.element, isInput: $0.isInput) }
        shown.overlay.close()
        takeCommandKeys(after: key)
        var search = Search(overlay: PaletteOverlay(window: shown.window))
        search.isHoldingCommand = CGEventSource.flagsState(.combinedSessionState).isOnlyCommand
        search.commandMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] in
            self?.session?.search?.isHoldingCommand = $0.cgEvent?.flags.isOnlyCommand == true
            self?.drawSearch()
        }
        self.session?.search = search
        drawSearch()

        let isCancelled = { [flag = search.isCancelled] in flag.withLock { $0 } }
        // アプリが1つ固まっていても、ほかのアプリの名前は読めるように
        let replyLimit: TimeInterval = session.isSystem ? TimeInterval(MenuBarExtras.replyLimit) : .infinity
        read(.targets, on: session.queue, isCancelled: isCancelled) {
            NameReader.read(targets, replyLimit: replyLimit, isCancelled: isCancelled)
        } store: { $0.names = $1.map { $0.first ?? "" } } names: { $0 }

        let others = DispatchQueue.global(qos: .userInteractive), pid = session.app.processIdentifier
        read(.apps, on: others, isCancelled: isCancelled) {
            InstalledApp.all()
        } store: { $0.apps = $1 } names: { $0.map { [$0.name, $0.fileName] } }
        read(.commands, on: others, isCancelled: isCancelled) {
            MenuCommand.read(pid: pid, isCancelled: isCancelled)
        } store: { $0.commands = $1 } names: { $0.map { [$0.title] } }
    }

    /// 1つの種類を読んで、パレットに足す。
    private func read<Found>(
        _ source: SearchSource, on queue: DispatchQueue, isCancelled: @escaping () -> Bool, _ find: @escaping () -> Found,
        store: @escaping (inout Search, Found) -> Void, names: @escaping (Found) -> [[String]]
    ) {
        queue.async { [weak self] in
            guard !isCancelled() else { return }
            let started = ContinuousClock.now
            let found = find(), names = names(found)
            guard !isCancelled() else { return }
            let search = NameSearch(names: names)
            let elapsed = ContinuousClock.now - started
            DispatchQueue.main.async {
                guard let self, !isCancelled(), self.session?.search != nil else { return }
                self.log.notice("""
                    名前 \(String(describing: source), privacy: .public) \(names.count { !$0.isEmpty })/\(names.count) \(elapsed.milliseconds)ms
                    """)
                store(&self.session!.search!, found)
                self.session?.search?.input.add(search, for: source)
                self.drawSearch()
                self.replay()
            }
        }
    }

    private func search(_ key: KeyCapture.Key, at time: TimeInterval) {
        guard let session, var input = session.search?.input else { return }
        let number = input.typed.isEmpty ? nil : key.number, numbered = input.numbered(limit: Self.rowLimit)
        // 狭めるだけにする。⌘ つきの文字で広げると、「/」だけで開いたときに、⌘W などがアプリに届かなくなる。
        if case .character(_, let modifier) = key, modifier != .command { takeCommandKeys(after: key) }
        let canHandle = if let number {
            input.isReady || numbered.count >= number
        } else {
            switch key {
            case .enter: input.isTargetFixed
            case .tab, .down: input.canMove(by: 1)
            case .up: input.canMove(by: -1)
            default: true
            }
        }
        // 待たせているキーがあれば、打たれた順を守るために、続くキーも待たせる
        guard canHandle, session.pending.isEmpty else {
            self.session?.pending.append((key, time))
            return
        }
        if let number {
            guard numbered.count >= number else { return NSSound.beep() }
            return choose(input.matches[numbered[number - 1]], modifier: nil, key: key, at: time)
        }
        switch key {
        case .character(let character, _): input.type(character)
        case .space: input.type(" ")
        case .delete:
            if input.typed.isEmpty { return endSearch() }
            input.deleteLast()
        // 長押しで全部消しても、ラベルには戻らない
        case .repeatedDelete: input.deleteLast()
        case .tab, .down: input.move(by: 1)
        case .up: input.move(by: -1)
        case .enter(let modifier):
            guard let target = input.target else { return NSSound.beep() }
            return choose(target, modifier: modifier, key: key, at: time)
        default: return
        }
        self.session?.search?.input = input
        drawSearch()
    }

    private func choose(
        _ match: SearchInput.Match, modifier: KeyCapture.Modifier?, key: KeyCapture.Key, at time: TimeInterval
    ) {
        guard let search = session?.search, let shown = session?.shown else { return }
        switch match.source {
        case .targets: press(shown.targets[match.index], modifier: modifier, key: key, at: time)
        case .apps: open(search.apps[match.index], key: key, at: time)
        case .commands: run(search.commands[match.index], key: key, at: time)
        }
    }

    private func drawSearch() {
        guard let session, let search = session.search, let shown = session.shown else { return }
        let input = search.input
        // 決まる前に見せると、return で別のものが動くことがある
        let selected = input.isTargetFixed ? input.selected : nil
        let found = input.sections(limit: Self.rowLimit)
        let numbered = search.isHoldingCommand ? input.numbered(limit: Self.rowLimit) : []
        // 起動キーの数字は、打っても選べないので出さない
        let taken = config.paletteKeys(isHoldingCommand: false)
        func number(of index: Int) -> Int? {
            guard let number = numbered.firstIndex(of: index).map({ $0 + 1 }),
                  let keyCode = Keys.letters[Character("\(number)")], taken.contains(keyCode) else { return nil }
            return number
        }
        let sections = found.map { section in
            PaletteOverlay.Section(
                title: title(of: section.source), count: section.count,
                rows: section.rows.map { index in
                    var row = row(input.matches[index], in: search)
                    row.number = number(of: index)
                    return row
                },
                selected: selected.flatMap { section.rows.contains($0) ? $0 - section.rows.lowerBound : nil })
        }
        // 部品は、いつも matches の先頭に並ぶ
        let targets = input.matches.prefix { $0.source == .targets }
        search.overlay.update(.init(
            typed: input.typed, isReady: input.isReady, sections: sections,
            targets: targets.enumerated().map { index, match in
                .init(
                    frame: shown.targets[match.index].frame, isListed: found.first?.rows.contains(index) == true,
                    number: number(of: index))
            },
            selected: selected.flatMap { targets.indices.contains($0) ? $0 : nil }))
    }

    private func title(of source: SearchSource) -> String {
        switch source {
        case .targets: return Language.text("On screen", "画面のボタン")
        case .apps: return Language.text("Apps", "アプリ")
        case .commands:
            let name = session?.app.localizedName ?? ""
            return Language.text("\(name) menus", "\(name)の操作")
        }
    }

    private func row(_ match: SearchInput.Match, in search: Search) -> PaletteOverlay.Row {
        switch match.source {
        case .targets: return .init(title: search.names[match.index])
        case .apps:
            let app = search.apps[match.index]
            return .init(title: app.name, icon: NSWorkspace.shared.icon(forFile: app.url.path))
        case .commands:
            let command = search.commands[match.index]
            return .init(title: command.title, place: command.path.joined(separator: " › "), shortcut: command.shortcut)
        }
    }

    /// ラベルに戻る。
    private func endSearch() {
        // ラベルがないのに戻ると、何も見えないまま、キーを受け取り続ける
        if session?.shown?.targets.isEmpty == true { return cancel("部品なし") }
        session?.search?.close()
        session?.search = nil
        session?.keys.commandKeys = config.commandKeys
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
        let reason = "決定 \(Int(frame.width))x\(Int(frame.height))"
        if target.isInDock {
            finish(reason, owner: target.menuOwner, key: key, at: time)
            // ポインタを外すと隠れ、乗せるとアイコンが動くので、クリックを使わずに押す
            perform(modifier == .shift ? kAXShowMenuAction : kAXPressAction, on: target.element)
            return
        }
        let button: CGMouseButton = modifier == .shift ? .right : .left
        menuKeys?.stop("次のラベル")
        menuKeys = session.menuKeys[target.menuOwner]
        cancel(reason)
        // 入力欄を押したら、続けて文字を打てるように、モードを終える
        let continues = session.isRepeating && !(target.isInput && button == .left)
        if continues { menuKeys?.onOpen = { [weak self] in self?.pauseForMenu() } }
        menuKeys?.start()
        let point = CGPoint(x: frame.midX, y: frame.midY)
        Mouse.click(at: point, button: button, flags: modifier == .command ? .maskCommand : [])
        // 入力欄では、続けて打った文字をそのまま入れる。⌘ と一緒の数字は、文字にならないので、2回目を待つ。
        if modifier == nil, !target.isInput || key.number != nil {
            menuKeys?.waitForSecondPress(of: key, at: time) { [weak self] in
                self?.log.notice("ダブルクリック")
                Mouse.click(at: point, button: .left, count: 2)
                // 画面が変わるので、次のラベルを待ち直す
                guard let self, self.session?.isRepeating == true else { return }
                self.cancel("ダブルクリック")
                self.beginNext(focusedInput: focusedInput, after: key)
            }
        }
        if continues { beginNext(focusedInput: focusedInput, after: key) }
    }

    private func open(_ app: InstalledApp, key: KeyCapture.Key, at time: TimeInterval) {
        guard let session else { return }
        finish("アプリを開く", owner: session.app.processIdentifier, key: key, at: time)
        NSWorkspace.shared.openApplication(at: app.url, configuration: .init()) { [log] _, error in
            guard let error = error as NSError? else { return }
            log.error("アプリを開けない: \(error.domain, privacy: .public) \(error.code)")
            DispatchQueue.main.async { NSSound.beep() }
        }
    }

    private func run(_ command: MenuCommand, key: KeyCapture.Key, at time: TimeInterval) {
        guard let session else { return }
        finish("メニューの操作", owner: session.app.processIdentifier, key: key, at: time)
        perform(kAXPressAction, on: command.element)
        if session.isRepeating { beginNext(focusedInput: session.focusedInput, after: key) }
    }

    /// 何かを選んで、ラベルかパレットを閉じる。owner は、選んだものを持つアプリ。
    /// key は、選んだキー。続けて打たれても、次に前面に来るアプリに届けない。
    private func finish(_ reason: String, owner: pid_t, key: KeyCapture.Key, at time: TimeInterval) {
        guard let session else { return }
        menuKeys?.stop("次のラベル")
        menuKeys = session.menuKeys[owner]
        cancel(reason)
        menuKeys?.start()
        menuKeys?.waitForSecondPress(of: key, at: time, survivesSwitch: true) {}
    }

    /// 相手の返事を待つので、ほかのスレッドで動かす。
    private func perform(_ action: String, on element: AXUIElement) {
        DispatchQueue.global(qos: .userInteractive).async { [log] in
            AXUIElementSetMessagingTimeout(element, 1)
            let error = AXUIElementPerformAction(element, action as CFString)
            guard error != .success else { return }
            log.error("操作の失敗: \(error.rawValue)")
            // 確認の窓を出す操作は、できていても、返事が遅れてこうなることがある
            if error != .cannotComplete { DispatchQueue.main.async { NSSound.beep() } }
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
    /// ⌘ と一緒に打たれた、1〜9 の数字
    var number: Int? {
        guard case .character(let character, .command) = self, let number = character.wholeNumberValue else { return nil }
        return number > 0 ? number : nil
    }

    /// 記録用。打った文字は含めない。
    var kind: String {
        switch self {
        case .character: "文字"
        case .enter: "return"
        case .delete, .repeatedDelete: "delete"
        case .escape: "escape"
        case .space: "space"
        case .tab: "tab"
        case .up, .down: "上下"
        case .other: "その他"
        case .shortcut: "修飾キーつき"
        }
    }
}
