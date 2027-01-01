import AppKit
import NekoteCore

/// ~/.config/nekote/config.json を読み、保存されるたびに読み直す。
final class ConfigStore {
    var onChange: (Result<Config, Config.Invalid>) -> Void = { _ in }

    private let url = FileManager.default.homeDirectoryForCurrentUser
        .appending(path: ".config/nekote/config.json")
    private var source: DispatchSourceFileSystemObject?
    private var reload: DispatchWorkItem?

    func start() {
        if !FileManager.default.fileExists(atPath: url.path) { writeDefault() }
        load()
    }

    func openInEditor() {
        if !FileManager.default.fileExists(atPath: url.path) { writeDefault() }
        guard let editor = NSWorkspace.shared.urlForApplication(toOpen: .plainText) else { return }
        NSWorkspace.shared.open([url], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
    }

    private func writeDefault() {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Config().encoded().write(to: url)
    }

    private func load() {
        watch()
        do {
            guard let data = try? Data(contentsOf: url) else {
                throw Config.Invalid(message: Language.text("Can't read the settings file", "設定ファイルを読めません"))
            }
            onChange(.success(try Config.parse(data)))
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
