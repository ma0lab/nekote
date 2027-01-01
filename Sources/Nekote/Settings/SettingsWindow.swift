import AppKit
import NekoteCore
import SwiftUI

final class SettingsWindow: NSObject, NSWindowDelegate {
    static let size = CGSize(width: 768, height: 480)

    let model: SettingsModel
    private var window: NSWindow?

    init(store: ConfigStore) {
        model = SettingsModel(store: store)
        super.init()
    }

    func show() {
        model.page = nil
        let window = window ?? make()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        model.page = nil // 窓を閉じただけでは onDisappear が来ず、キーの登録待ちが残る
        if NSColorPanel.sharedColorPanelExists { NSColorPanel.shared.close() }
        NSApp.hide(nil) // 前面に残ると起動キーが効かないので、元のアプリに戻す
    }

    func make() -> NSWindow {
        let window = Window(
            contentRect: CGRect(origin: .zero, size: Self.size),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = Language.text("Nekote Settings", "Nekote の設定")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        let view = NSHostingView(rootView: SettingsView(model: model).ignoresSafeArea())
        view.sizingOptions = [] // 題名の帯のぶんまで、窓を大きくさせない
        window.contentView = view
        let back = NSTitlebarAccessoryViewController()
        back.layoutAttribute = .leading
        back.view = NSHostingView(rootView: BackButton(model: model))
        back.view.frame.size = CGSize(width: 30, height: 28)
        window.addTitlebarAccessoryViewController(back)
        window.setContentSize(Self.size)
        window.center()
        return window
    }

    /// メニューバーを持たないアプリなので、⌘W を自分で受け取る。
    private final class Window: NSWindow {
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            let held = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if held == .command, event.charactersIgnoringModifiers == "w" {
                performClose(nil)
                return true
            }
            return super.performKeyEquivalent(with: event)
        }
    }
}
