import AppKit

/// この Mac で開けるアプリ
struct InstalledApp {
    let url: URL
    let name: String
    /// 画面に出る名前と違う、ファイルの名前。「メモ」を notes と打っても見つかる。
    let fileName: String

    /// 動いているものを先に、名前の順に並べる。
    static func all() -> [InstalledApp] {
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
            .compactMap { app in app.bundleURL.map { (url: resolve($0), id: app.bundleIdentifier) } }
        let runningURLs = Set(running.map(\.url))
        let folders = ["/Applications", "/System/Applications", NSHomeDirectory() + "/Applications"]
        let found = Set(folders.flatMap { apps(in: URL(fileURLWithPath: $0), depth: 1) })
        return merge(found, running: running) { Bundle(url: $0)?.bundleIdentifier }.map { url in
            InstalledApp(url: url, name: name(of: url), fileName: url.deletingPathExtension().lastPathComponent)
        }.sorted {
            let isRunning = (runningURLs.contains($0.url), runningURLs.contains($1.url))
            if isRunning.0 != isRunning.1 { return isRunning.0 }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    /// 画面に出る名前
    static func name(of app: URL) -> String {
        let name = FileManager.default.displayName(atPath: app.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    /// 見つけたものに、動いているものを足す。Discord のように、更新した本体が別の所で動くアプリは、動いているほうだけを残す。
    /// 見つけたものどうしは、bundle ID が同じでも残す。Xcode と Xcode-beta は、並べて使える。
    static func merge(_ found: Set<URL>, running: [(url: URL, id: String?)], id: (URL) -> String?) -> Set<URL> {
        let moved = Set(running.filter { !found.contains($0.url) }.compactMap(\.id))
        let copies = moved.isEmpty ? [] : found.filter { id($0).map(moved.contains) == true }
        return found.subtracting(copies).union(running.map(\.url))
    }

    /// depth は、中のフォルダを何段まで見るか。「ユーティリティ」などのため。
    static func apps(in folder: URL, depth: Int) -> [URL] {
        // Safari は、隠し属性の付いたリンクなので、.skipsHiddenFiles を使うと見つからない
        let items = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        return items.filter { !$0.lastPathComponent.hasPrefix(".") }.flatMap { item -> [URL] in
            if item.pathExtension == "app" { return [resolve(item)] }
            let isFolder = (try? item.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            return isFolder && depth > 0 ? apps(in: item, depth: depth - 1) : []
        }
    }

    /// 動いている Safari の場所は、リンクの先になる。standardizedFileURL は、リンクをたどらない。
    private static func resolve(_ url: URL) -> URL {
        URL(fileURLWithPath: url.resolvingSymlinksInPath().path, isDirectory: true)
    }
}
