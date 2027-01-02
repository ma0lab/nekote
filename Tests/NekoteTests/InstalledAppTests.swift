import Foundation
import Testing
@testable import Nekote

private func app(_ path: String) -> URL { URL(fileURLWithPath: path, isDirectory: true) }

private let ids = [
    app("/Applications/Discord.app"): "discord", app("/Applications/Xcode.app"): "xcode",
    app("/Applications/Xcode-beta.app"): "xcode",
]
private let found = Set(ids.keys)

@Test func 別の所で動いているアプリは動いているほうだけを残す() {
    let moved = app("/Users/me/Library/discord/Discord.app")
    #expect(InstalledApp.merge(found, running: [(moved, "discord")]) { ids[$0] }
        == found.subtracting([app("/Applications/Discord.app")]).union([moved]))
}

@Test func 見つけたものが動いていれば同じIDのものも残す() {
    #expect(InstalledApp.merge(found, running: [(app("/Applications/Xcode.app"), "xcode")]) { ids[$0] } == found)
}

@Test func 動いているものが全部見つかっていればIDを読まない() {
    var count = 0
    _ = InstalledApp.merge(found, running: [(app("/Applications/Xcode.app"), "xcode")]) { _ in
        count += 1
        return nil
    }
    #expect(count == 0)
}

@Test func IDのないアプリが動いていても何も外さない() {
    let other = app("/Users/me/Other.app")
    #expect(InstalledApp.merge(found, running: [(other, nil)]) { _ in nil } == found.union([other]))
}

@Test func 隠し属性の付いたリンクは先を見つけて点で始まるものは除く() throws {
    let files = FileManager.default
    let root = files.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? files.removeItem(at: root) }
    let folder = root.appending(path: "Applications"), linked = root.appending(path: "System/Safari.app")
    for url in [linked, folder.appending(path: "Tools/Inner.app"), folder.appending(path: ".Hidden.app")] {
        try files.createDirectory(at: url, withIntermediateDirectories: true)
    }
    let link = folder.appending(path: "Safari.app")
    try files.createSymbolicLink(at: link, withDestinationURL: linked)
    #expect(lchflags(link.path, UInt32(UF_HIDDEN)) == 0)

    let apps = InstalledApp.apps(in: folder, depth: 1)
    #expect(Set(apps.map(\.lastPathComponent)) == ["Safari.app", "Inner.app"])
    let safari = try #require(apps.first { $0.lastPathComponent == "Safari.app" })
    #expect(safari.path.hasSuffix("/System/Safari.app"), "動いているときと同じ場所にする")
    #expect(InstalledApp.merge(Set(apps), running: [(safari, "safari")]) { _ in "safari" } == Set(apps))
}
