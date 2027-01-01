import AppKit
import NekoteCore

/// ~/.config/nekote/config.json を読み、保存されるたびに読み直す。
final class ConfigStore {
    var onChange: (Result<Config, Config.Invalid>) -> Void = { _ in }
    /// 保存できなかったときの説明。ファイルと設定がそろったら nil。
    var onSaveProblem: (String?) -> Void = { _ in }

    private let url: URL
    private var source: DispatchSourceFileSystemObject?
    private var reload: DispatchWorkItem?
    private var unsaved: Config?
    private var saving: DispatchWorkItem?

    init(url: URL = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".config/nekote/config.json")) {
        self.url = url
    }

    func start() {
        if !FileManager.default.fileExists(atPath: url.path) { writeDefault() }
        load()
    }

    func openInEditor() {
        if !FileManager.default.fileExists(atPath: url.path) { writeDefault() }
        guard let editor = NSWorkspace.shared.urlForApplication(toOpen: .plainText) else { return }
        NSWorkspace.shared.open([url], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
    }

    /// 設定画面からの変更。すぐに反映し、ファイルには、続けて変えている間は書かない。
    func save(_ config: Config) {
        unsaved = config
        onChange(.success(config))
        saving?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.flush() }
        saving = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    /// まだ書いていない変更を、ファイルに書く。
    func flush() {
        guard let config = unsaved else { return }
        unsaved = nil
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            // リンクで置いてある設定ファイルを、ただのファイルに置き換えない
            try config.encoded().write(to: url.resolvingSymlinksInPath(), options: .atomic)
            onSaveProblem(nil)
        } catch {
            onSaveProblem(Language.text("Can't save the settings file", "設定ファイルに保存できません"))
        }
    }

    private func writeDefault() {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Config().encoded().write(to: url)
    }

    private func load() {
        watch()
        // 書く前の変更があるときは、書いたあとに読み直す
        guard unsaved == nil else { return }
        do {
            guard let data = try? Data(contentsOf: url) else {
                throw Config.Invalid(message: Language.text("Can't read the settings file", "設定ファイルを読めません"))
            }
            onChange(.success(try Config.parse(data)))
            onSaveProblem(nil)
        } catch {
            onChange(.failure(error as? Config.Invalid ?? .init(message: Language.text("Can't read the settings file", "設定ファイルを読めません"))))
        }
    }

    /// 保存のときにファイルを置き換えるエディタがあるので、変わるたびに見張り直す。
    private func watch() {
        source?.cancel()
        source = nil
        let descriptor = open(url.path, O_EVTONLY)
        guard descriptor >= 0 else {
            scheduleReload(after: 1)
            return
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: [.write, .extend, .delete, .rename], queue: .main)
        source.setEventHandler { [weak self] in self?.scheduleReload(after: 0.1) }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        self.source = source
    }

    private func scheduleReload(after delay: TimeInterval) {
        reload?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.load() }
        reload = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }
}
