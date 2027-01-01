import Foundation
import NekoteCore
import Testing
@testable import Nekote

@MainActor @Suite(.serialized) final class ConfigStoreTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "nekote-\(UUID().uuidString)")
    private var file: URL { folder.appending(path: "config.json") }
    private lazy var store = ConfigStore(url: file)
    private lazy var model = SettingsModel(store: store)

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: folder)
    }

    private func start() {
        store.onChange = { [model] in model.apply($0) }
        store.onSaveProblem = { [model] in model.saveProblem = $0 }
        store.start()
    }

    private func saved() -> Config? { try? Config.parse(Data(contentsOf: file)) }

    private func wait(until condition: () -> Bool) async throws {
        for _ in 0..<150 where !condition() { try await Task.sleep(for: .milliseconds(20)) }
    }

    @Test func 壊れたファイルは上書きしない() throws {
        try Data("{".utf8).write(to: file)
        start()
        #expect(model.problem != nil)
        model.update { $0.label.fontSize = 20 }
        store.flush()
        #expect(try Data(contentsOf: file) == Data("{".utf8))
    }

    @Test func リンクで置いたファイルは保存してもリンクのまま() throws {
        let real = folder.appending(path: "real.json")
        try Config().encoded().write(to: real)
        try FileManager.default.createSymbolicLink(at: file, withDestinationURL: real)
        start()
        model.update { $0.label.fontSize = 20 }
        store.flush()
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: file.path) == real.path)
        #expect(try Config.parse(Data(contentsOf: real)).label.fontSize == 20)
    }

    @Test func 続けて変えたら最後の値だけを書く() async throws {
        start()
        for size in [20.0, 21, 22] { model.update { $0.label.fontSize = size } }
        #expect(saved() == Config())
        try await wait { saved() != Config() }
        #expect(saved()?.label.fontSize == 22)
        #expect(model.config.label.fontSize == 22)
    }

    @Test func 保存に失敗しても次の変更で保存できる() throws {
        start()
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        model.update { $0.label.fontSize = 20 }
        store.flush()
        #expect(model.saveProblem != nil)
        #expect(model.problem == nil)
        #expect(saved() == Config())

        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        model.update { $0.label.fontSize = 21 }
        store.flush()
        #expect(model.saveProblem == nil)
        #expect(saved()?.label.fontSize == 21)
    }

    @Test func 手で直したファイルを読み直す() async throws {
        start()
        try Data(#"{"label": {"fontSize": 20}}"#.utf8).write(to: file, options: .atomic)
        try await wait { model.config.label.fontSize == 20 }
        #expect(model.config.label.fontSize == 20)
        // 置き換えられたあとのファイルも、見張り続ける
        try Data(#"{"label": {"fontSize": 21}}"#.utf8).write(to: file, options: .atomic)
        try await wait { model.config.label.fontSize == 21 }
        #expect(model.config.label.fontSize == 21)
    }

    @Test func 押し方を切り替えても前のキーを覚えている() {
        start()
        model.update { $0.hotkey = "double leftoption" }
        model.update { $0.hotkey = "shift+cmd+space" }
        #expect(model.lastDoubleTap == .leftoption)
        model.update { $0.hotkey = "double leftoption" }
        #expect(model.lastCombination?.text == "shift+cmd+space")
    }

    @Test func 使えるキーは全部キーボードの絵にある() {
        #expect(Set(LettersPage.rows.joined()) == Set(Keys.letters.keys))
    }
}
