import AppKit
import ApplicationServices
import NekoteCore
import os

/// ラベルを押したあとのキーを受け取る。同じ文字が続けば知らせ、開いたメニューが出ている間は WASD を矢印キーにする。
final class MenuKeys {
    /// 押してから、メニューが開くのを待つ時間（秒）
    private static let openLimit: TimeInterval = 2
    /// メニューの中身を問い合わせるときに、返事を待つ時間（秒）
    private static let replyLimit: Float = 0.2

    private struct TimedOut: Error {}

    /// メニューが開いた知らせを受けた
    var onOpen: () -> Void = {}
    /// 開いたメニューが、全部閉じた
    var onClose: () -> Void = {}

    private var pid: pid_t
    /// メニューの窓を出す別のアプリ。あれば、知らせではなく窓で見分ける。
    private let windowOwner: String?
    private var observer: AXObserver?
    private var tap: KeyTap?
    private var filter = MenuKeyFilter()
    /// 見守っている間だけある
    private var watch: MenuWatch?
    /// 次のキーが打たれるまでの間だけある。action は、2回目が打たれたときにすること。
    /// survivesSwitch なら、アプリが切り替わっても待ち続ける。
    private var secondPress: (press: SecondPress<KeyCapture.Key>, survivesSwitch: Bool, action: () -> Void)?
    private var isStopped = false
    private let queue = DispatchQueue(label: "com.ma0lab.nekote.menu", qos: .userInteractive)
    private let log = Logger(subsystem: "com.ma0lab.nekote", category: "menu")

    init(pid: pid_t, windowOwner: String? = nil) {
        self.pid = pid
        self.windowOwner = windowOwner
        // Dock は、メニューが開いた知らせを出さない（登録に失敗する）
        guard windowOwner == nil else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        queue.async { [weak self] in
            let observer = Self.makeObserver(pid: pid, context: context)
            DispatchQueue.main.async { self?.didRegister(observer) }
        }
    }

    /// ラベルを押す直前に呼ぶ。メニューが開かなくても、最大2秒はキーを受け取り、押したままのラベルの文字を捨てる。
    func start() {
        watch = MenuWatch(ignored: Self.menuWindows(of: windowOwner.flatMap(Self.pid(of:)) ?? pid))
        tap = KeyTap { [weak self] in self?.handle($0, $1) }
        guard tap != nil else { return stop("キーを受け取れない") }
        if let observer { listen(to: observer) }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.openLimit) { [weak self] in
            guard let self, self.watch?.isOpened == false else { return }
            self.stop("メニューが開かない")
        }
        if let windowOwner { waitForWindow(of: windowOwner) }
    }

    /// 左クリックを送った直後に呼ぶ。key は、クリックに使ったキー。time は、それが打たれた時刻。
    func waitForSecondPress(
        of key: KeyCapture.Key, at time: TimeInterval, survivesSwitch: Bool = false, then action: @escaping () -> Void
    ) {
        guard !isStopped else { return }
        secondPress = (SecondPress(of: key, until: time + NSEvent.doubleClickInterval), survivesSwitch, action)
    }

    /// クリックの次に打たれたキーを渡す。同じキーがもう一度打たれたなら、知らせて true を返す。
    func takeSecondPress(_ key: KeyCapture.Key, at time: TimeInterval) -> Bool {
        guard let secondPress else { return false }
        self.secondPress = nil
        guard secondPress.press.matches(key, at: time) else { return false }
        secondPress.action()
        return true
    }

    /// 押したことをアプリに伝えていないキーを渡す。離したことも、アプリに伝えない。
    func swallow(_ keys: Set<UInt16>) { filter.swallow(keys) }

    /// Dock で押すとアプリが切り替わるので、2回目を待っていれば、終わらせない。
    func appSwitched() {
        if secondPress?.survivesSwitch == true { return }
        stop("アプリの切り替え")
    }

    /// 矢印に置き換えたキーか、捨てているキーが押されていれば、離されるまでキーを受け取り続ける。
    func stop(_ reason: String) {
        guard !isStopped else { return }
        isStopped = true
        watch = nil
        secondPress = nil
        filter.isEnabled = false
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        observer = nil
        if !filter.isHolding { tap = nil }
        log.notice("終わった: \(reason, privacy: .public)")
    }

    private static func makeObserver(pid: pid_t, context: UnsafeMutableRawPointer) -> AXObserver? {
        let app = AXUIElementCreateApplication(pid)
        // クリックの直後は忙しいアプリがあり、短いと登録に失敗して、次のメニューに気づけない
        AXUIElementSetMessagingTimeout(app, 3)
        let opened: AXObserverCallback = { _, menu, _, context in
            Unmanaged<MenuKeys>.fromOpaque(context!).takeUnretainedValue().didOpen(menu)
        }
        var observer: AXObserver?
        guard AXObserverCreate(pid, opened, &observer) == .success, let observer,
              AXObserverAddNotification(observer, app, kAXMenuOpenedNotification as CFString, context) == .success
        else { return nil }
        return observer
    }

    private func didRegister(_ observer: AXObserver?) {
        guard let observer else { return log.error("メニューが開いた知らせを受け取れない") }
        guard !isStopped else { return }
        self.observer = observer
        if watch != nil { listen(to: observer) }
    }

    private func listen(to observer: AXObserver) {
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    }

    func handle(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        let time = ProcessInfo.processInfo.systemUptime
        if type == .keyDown, !event.isRepeat {
            // ⌘ と一緒に押したラベルも、2回目を見分ける
            let key = KeyCapture.Key(keyCode: event.keyCode, flags: event.flags, commandKeys: [event.keyCode])
            if takeSecondPress(key, at: time) {
                swallow([event.keyCode])
                return nil
            }
        }
        let hasModifier = event.flags.hasShortcutModifier
        if type == .keyDown, hasModifier, !event.isRepeat {
            // Spotlight などが開いて、メニューを出したまま入力先が変わることがある
            watch = nil
            filter.isEnabled = false
            DispatchQueue.main.async { [weak self] in self?.stop("ショートカット") }
        }
        let action = type == .keyUp ? filter.release(event.keyCode) : filter.press(
            event.keyCode, isRepeat: event.isRepeat, hasModifier: hasModifier, at: time)
        if isStopped, !filter.isHolding {
            DispatchQueue.main.async { [weak self] in self?.tap = nil }
        }
        switch action {
        case .pass: return event
        case .drop: return nil
        case .replace(let arrow): return Self.arrowEvent(arrow, isDown: type == .keyDown, isRepeat: event.isRepeat)
        }
    }

    static func arrowEvent(_ arrow: UInt16, isDown: Bool, isRepeat: Bool) -> CGEvent? {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: arrow, keyDown: isDown)
        event?.flags = [.maskNumericPad, .maskSecondaryFn]
        event?.setIntegerValueField(.keyboardEventAutorepeat, value: isRepeat ? 1 : 0)
        return event
    }

    private func didOpen(_ menu: AXUIElement) {
        // ここからは、メニューの中を動くキーかもしれない
        secondPress = nil
        queue.async { [weak self] in
            let hasSearch = (try? Self.hasSearchField(menu)) ?? true
            DispatchQueue.main.async { self?.opened(hasSearch: hasSearch) }
        }
    }

    /// 持ち主は、必要なときに起動し、いつの間にか終わるので、毎回探す。
    private func waitForWindow(of owner: String) {
        // stop か2秒の上限で終わる
        guard let watch, !watch.isOpened else { return }
        queue.asyncAfter(deadline: .now() + 0.03) { [weak self] in
            let found = Self.pid(of: owner).flatMap { watch.needsFocus(windows: Self.menuWindows(of: $0)) ? nil : $0 }
            DispatchQueue.main.async {
                if let found { self?.menuShown(by: found) } else { self?.waitForWindow(of: owner) }
            }
        }
    }

    private func menuShown(by pid: pid_t) {
        guard watch != nil else { return }
        self.pid = pid
        // ここからは、メニューの中を動くキーかもしれない
        secondPress = nil
        opened(hasSearch: false)
    }

    private func opened(hasSearch: Bool) {
        guard let isFirst = watch?.opened(hasSearch: hasSearch, at: ProcessInfo.processInfo.systemUptime) else { return }
        filter.isEnabled = watch?.isEnabled == true
        guard isFirst else { return }
        log.notice("メニューが開いた")
        onOpen()
        check(after: 0)
    }

    /// 閉じた知らせは届かないことがあるので、出ているかを見続ける。
    private func check(after delay: TimeInterval) {
        guard let watch else { return }
        queue.asyncAfter(deadline: .now() + delay) { [weak self, pid] in
            let time = ProcessInfo.processInfo.systemUptime
            let windows = Self.menuWindows(of: pid)
            let isItemFocused = watch.needsFocus(windows: windows) && Self.isItemFocused(in: pid)
            DispatchQueue.main.async { self?.saw(windows, isItemFocused: isItemFocused, at: time) }
        }
    }

    private func saw(_ windows: Set<Int>, isItemFocused: Bool, at time: TimeInterval) {
        guard let next = watch?.saw(windows: windows, isItemFocused: isItemFocused, at: time) else { return }
        filter.isEnabled = watch?.isEnabled == true
        switch next {
        case .check(let delay): check(after: delay)
        case .end:
            stop("メニューが出ていない")
            onClose()
        }
    }

    private static func pid(of bundleID: String) -> pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.processIdentifier
    }

    private static func menuWindows(of pid: pid_t) -> Set<Int> {
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[CFString: Any]] ?? []
        let level = Int(CGWindowLevelForKey(.popUpMenuWindow))
        return Set(windows.filter {
            $0[kCGWindowLayer] as? Int == level && $0[kCGWindowOwnerPID] as? pid_t == pid
        }.compactMap { $0[kCGWindowNumber] as? Int })
    }

    private static func isItemFocused(in pid: pid_t) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, replyLimit)
        guard let focused = app.element(kAXFocusedUIElementAttribute) else { return false }
        AXUIElementSetMessagingTimeout(focused, replyLimit)
        return [kAXMenuRole, kAXMenuItemRole].contains(focused.role)
    }

    /// 「ヘルプ」のように、メニューの先頭に検索欄がある。
    private static func hasSearchField(_ menu: AXUIElement) throws -> Bool {
        func read(_ element: AXUIElement, _ attribute: String) throws -> CFTypeRef? {
            AXUIElementSetMessagingTimeout(element, replyLimit)
            let (value, error) = element.read(attribute)
            if error == .cannotComplete { throw TimedOut() }
            return value
        }
        let items = try read(menu, kAXChildrenAttribute) as? [AXUIElement] ?? []
        guard let first = items.first else { return false }
        let parts = try read(first, kAXChildrenAttribute) as? [AXUIElement] ?? []
        return try parts.contains { try read($0, kAXRoleAttribute) as? String == kAXTextFieldRole }
    }
}
