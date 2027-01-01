import NekoteCore
import SwiftUI

enum SettingsPage: CaseIterable {
    case hotkey, letters, look, apps

    /// 左のメニューに並べる、短い名前
    var name: String {
        switch self {
        case .hotkey: Language.text("Shortcut", "起動")
        case .letters: Language.text("Letters", "文字")
        case .look: Language.text("Look", "見た目")
        case .apps: Language.text("Excluded apps", "除外アプリ")
        }
    }

    var title: String {
        switch self {
        case .hotkey: Language.text("Shortcut", "起動")
        case .letters: Language.text("Label letters", "ラベルの文字")
        case .look: Language.text("Label look", "ラベルの見た目")
        case .apps: Language.text("Apps without labels", "ラベルを出さないアプリ")
        }
    }
}

final class SettingsModel: ObservableObject {
    @Published private(set) var config = Config()
    /// 設定ファイルが読めないときの説明。直るまでは、上書きしないように画面から変えられなくする。
    @Published private(set) var problem: String?
    /// 保存できなかったときの説明。次の変更でまた保存するので、画面は止めない。
    @Published var saveProblem: String?
    /// 起動キーを登録できなかったときの説明
    @Published var hotkeyProblem: String?
    @Published var page: SettingsPage?
    /// プリセットや、別の押し方に切り替えても、また戻れるように覚えておく
    var lastCustom: String?
    private(set) var lastCombination: Hotkey?
    private(set) var lastDoubleTap = ModifierKey.rightcmd

    private let store: ConfigStore

    init(store: ConfigStore) {
        self.store = store
    }

    func apply(_ result: Result<Config, Config.Invalid>) {
        switch result {
        case .success(let config):
            self.config = config
            problem = nil
            if config.preset == .custom { lastCustom = config.labelCharacters.uppercased() }
            switch Trigger(config.hotkey) {
            case .combination(let hotkey): lastCombination = hotkey
            case .doubleTap(let key): lastDoubleTap = key
            case nil: break
            }
        case .failure(let error):
            problem = error.message
        }
    }

    func update(_ change: (inout Config) -> Void) {
        guard problem == nil else { return }
        var new = config
        change(&new)
        if new != config { store.save(new) }
    }

    func openFile() { store.openInEditor() }
}
