import AppKit
import NekoteCore
import os

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = ConfigStore()
    private lazy var settings = SettingsWindow(store: store)
    private let hints = HintController()
    private let hotkey = GlobalHotkey()
    private var doubleTap: DoubleTapMonitor?
    private var statusItem: NSStatusItem!
    private var problem: String?
    /// 今、待ち受けている起動キー
    private var listening: String?
    private var logged: String?
    private let log = Logger(subsystem: "com.ma0lab.nekote", category: "config")

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = MenuBarIcon.image
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        hotkey.onPress = { [hints] in hints.toggle() }
        hints.onKey = { [weak self] in self?.doubleTap?.reset() }
        store.onChange = { [weak self] in
            self?.settings.model.apply($0)
            self?.apply($0)
        }
        store.onSaveProblem = { [weak self] in
            self?.settings.model.saveProblem = $0
            self?.showState()
        }
        store.start()
        Accessibility.requestPermission()
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.flush()
    }

    private func apply(_ result: Result<Config, Config.Invalid>) {
        switch result {
        case .success(let config):
            hints.config = config
            problem = listen(for: config) ? nil : Language.text(
                "Can't register the hotkey: \(config.hotkey)", "起動キーを登録できません: \(config.hotkey)")
            settings.model.hotkeyProblem = problem
        case .failure(let error):
            problem = error.message
        }
        showState()
    }

    private var warning: String? { problem ?? settings.model.saveProblem }

    private func showState() {
        statusItem.button?.appearsDisabled = warning != nil
        // 色や大きさを動かしている間、同じ記録を並べない
        let text = "設定を反映しました: \(warning ?? "問題なし") 起動=\(hints.config.hotkey)"
        guard text != logged else { return }
        logged = text
        log.notice("\(text, privacy: .public)")
    }

    private func listen(for config: Config) -> Bool {
        if config.hotkey == listening { return true }
        listening = nil
        hotkey.unregister()
        doubleTap = nil
        // parse で確かめた文字列なので、必ず読める
        switch Trigger(config.hotkey)! {
        case .combination(let combination):
            guard hotkey.register(combination) else { return false }
        case .doubleTap(let key):
            doubleTap = DoubleTapMonitor(key: key) { [hints] in hints.toggle() }
        }
        listening = config.hotkey
        return true
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let warning { menu.addItem(withTitle: "⚠ \(warning)", action: nil, keyEquivalent: "") }
        if !Accessibility.isTrusted {
            add(Language.text("Allow Accessibility…", "アクセシビリティを許可する…"), #selector(openPermission), to: menu)
        }
        add(Language.text("Settings…", "設定…"), #selector(openSettings), to: menu)
        add(Language.text("Open Settings File", "設定ファイルを開く"), #selector(openConfig), to: menu)
        menu.addItem(.separator())
        menu.addItem(withTitle: Language.text("Quit Nekote", "Nekote を終了"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func add(_ title: String, _ action: Selector, to menu: NSMenu) {
        menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
    }

    @objc private func openPermission() { Accessibility.openSettings() }
    @objc private func openSettings() { settings.show() }
    @objc private func openConfig() { store.openInEditor() }
}
