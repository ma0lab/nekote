import AppKit
import NekoteCore
import SwiftUI
import UniformTypeIdentifiers

struct AppsPage: View {
    @ObservedObject var model: SettingsModel
    @State private var selected: String?

    private var apps: [String] { model.config.excludedApps }

    var body: some View {
        Card {
            if apps.isEmpty {
                Text(Language.text("None", "なし"))
                    .foregroundStyle(Palette.quiet)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(apps, id: \.self) { id in
                            if id != apps.first { Separator() }
                            row(id)
                        }
                    }
                }
                .frame(height: min(CGFloat(apps.count) * 45 - 1, 300))
            }
            Separator()
            HStack(spacing: 2) {
                button("plus", Language.text("Add", "足す"), action: add)
                button("minus", Language.text("Remove", "外す"), action: remove)
                    .disabled(selected.map(apps.contains) != true)
                Spacer()
            }
            .padding(6)
        }
    }

    private func row(_ id: String) -> some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        return Button { selected = id } label: {
            HStack(spacing: 10) {
                Image(nsImage: url.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSWorkspace.shared.icon(for: .application))
                    .resizable()
                    .frame(width: 24, height: 24)
                Text(url.map(name) ?? id)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(selected == id ? Palette.line.opacity(0.7) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == id ? .isSelected : [])
    }

    private func name(of app: URL) -> String {
        let name = FileManager.default.displayName(atPath: app.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    private func button(_ symbol: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 26, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }

    private func add() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(filePath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        let ids = panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier }
        model.update { config in
            for id in ids where !config.excludedApps.contains(id) { config.excludedApps.append(id) }
        }
    }

    private func remove() {
        guard let selected else { return }
        model.update { $0.excludedApps.removeAll { $0 == selected } }
        self.selected = nil
    }
}
