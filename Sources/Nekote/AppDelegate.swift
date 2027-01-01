import AppKit
import NekoteCore
import os

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = ConfigStore()
    private let hints = HintController()
    private let hotkey = GlobalHotkey()
    private var doubleTap: DoubleTapMonitor?
    private var statusItem: NSStatusItem!
    private var problem: String?
    private let log = Logger(subsystem: "com.ma0lab.nekote", category: "config")

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "Nekote")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        hotkey.onPress = { [hints] in hints.toggle() }
        store.onChange = { [weak self] in self?.apply($0) }
        store.start()
        Accessibility.requestPermission()
    }

    private func apply(_ result: Result<Config, Config.Invalid>) {
        switch result {
        case .success(let config):
            hints.config = config
            problem = listen(for: config) ? nil : Language.text(
                "Can't register the hotkey: \(config.hotkey)", "起動キーを登録できません: \(config.hotkey)")
        case .failure(let error):
            problem = error.message
        }
        statusItem.button?.appearsDisabled = problem != nil
        log.notice("設定を読みました: \(self.problem ?? "問題なし", privacy: .public) 起動=\(self.hints.config.hotkey, privacy: .public)")
    }

    private func listen(for config: Config) -> Bool {
        hotkey.unregister()
        doubleTap = nil
        // parse で確かめた文字列なので、必ず読める
        switch Trigger(config.hotkey)! {
        case .combination(let combination):
            return hotkey.register(combination)
        case .doubleTap(let key):
            doubleTap = DoubleTapMonitor(key: key) { [hints] in hints.toggle() }
            return true
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let problem { menu.addItem(withTitle: "⚠ \(problem)", action: nil, keyEquivalent: "") }
        if !Accessibility.isTrusted {
            add(Language.text("Allow Accessibility…", "アクセシビリティを許可する…"), #selector(openPermission), to: menu)
        }
        add(Language.text("Open Settings File", "設定ファイルを開く"), #selector(openConfig), to: menu)
        menu.addItem(.separator())
        menu.addItem(withTitle: Language.text("Quit Nekote", "Nekote を終了"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func add(_ title: String, _ action: Selector, to menu: NSMenu) {
        menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
    }

    @objc private func openPermission() { Accessibility.openSettings() }
    @objc private func openConfig() { store.openInEditor() }
}
