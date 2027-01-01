import NekoteCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        Group {
            if let page = model.page { inside(page) } else { top }
        }
        .frame(width: SettingsWindow.size.width, height: SettingsWindow.size.height)
        .background(Palette.window)
        .foregroundStyle(Palette.ink)
    }

    private var top: some View {
        VStack(spacing: 0) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 156, height: 156) // 絵のまわりの余白も含む
                .accessibilityHidden(true)
            Text(verbatim: "Nekote")
                .font(.system(size: 28, weight: .light))
                .tracking(0.5)
                .padding(.top, 6)
            Text(Language.text("Version", "バージョン") + " " + version)
                .font(.system(size: 12, weight: .light))
                .foregroundStyle(Palette.quiet)
                .padding(.top, 6)
            Button(Language.text("Settings", "設定")) { model.page = .hotkey }
                .buttonStyle(EntryStyle())
                .padding(.top, 34)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
    }

    private func inside(_ page: SettingsPage) -> some View {
        HStack(spacing: 0) {
            VStack(spacing: 2) {
                ForEach(SettingsPage.allCases, id: \.self) { item in
                    Button(item.name) { model.page = item }
                        .buttonStyle(SideStyle(isSelected: item == page))
                        .accessibilityAddTraits(item == page ? .isSelected : [])
                }
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.top, 44)
            .frame(width: 176)
            .background(Palette.side)
            Palette.line.frame(width: 1)
            VStack(alignment: .leading, spacing: 16) {
                Text(page.title)
                    .font(.system(size: 17))
                    .accessibilityAddTraits(.isHeader)
                if let problem = model.problem ?? model.saveProblem { ProblemRow(text: problem, model: model) }
                content(page).disabled(model.problem != nil)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 44)
        }
    }

    @ViewBuilder private func content(_ page: SettingsPage) -> some View {
        switch page {
        case .hotkey: HotkeyPage(model: model)
        case .letters: LettersPage(model: model)
        case .look: LookPage(model: model)
        case .apps: AppsPage(model: model)
        }
    }
}

/// 窓の題名の帯に置く。中身の側に置くと、窓を動かす操作に取られて押せない。
struct BackButton: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        Button { model.page = nil } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.ink)
                .frame(width: 30, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut("[", modifiers: .command)
        .accessibilityLabel(Language.text("Back", "戻る"))
        .opacity(model.page == nil ? 0 : 1)
        .disabled(model.page == nil)
        .accessibilityHidden(model.page == nil)
    }
}

/// 設定ファイルを読めない・保存できないとき。
private struct ProblemRow: View {
    let text: String
    let model: SettingsModel

    var body: some View {
        HStack(spacing: 10) {
            Text(text).font(.system(size: 12))
            Button(Language.text("Open Settings File", "設定ファイルを開く")) { model.openFile() }.controlSize(.small)
        }
    }
}

enum Palette {
    static let window = adaptive(light: 0xFBFBFA, dark: 0x1E1E20)
    static let side = adaptive(light: 0xF4F4F2, dark: 0x252528)
    static let card = adaptive(light: 0xFFFFFF, dark: 0x2A2A2D)
    static let line = adaptive(light: 0xE6E6E4, dark: 0x3C3C40)
    static let ink = adaptive(light: 0x3A3A3E, dark: 0xE6E6E4)
    static let quiet = adaptive(light: 0x77777C, dark: 0x9C9CA2)
    static let key = adaptive(light: 0xD3D3D1, dark: 0x4A4A4F)

    private static func adaptive(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let value = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(hex: String(format: "#%06X", value))
        })
    }
}

private struct EntryStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Hover { isHovered in
            configuration.label
                .font(.system(size: 13))
                .frame(width: 112, height: 32)
                .background(Palette.line.opacity(configuration.isPressed ? 1 : isHovered ? 0.5 : 0), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.key))
                .contentShape(Rectangle())
        }
    }
}

private struct SideStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        Hover { isHovered in
            configuration.label
                .font(.system(size: 13))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Palette.line.opacity(isSelected ? 1 : isHovered ? 0.5 : 0), in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
    }
}

private struct Hover<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @State private var isHovered = false

    var body: some View {
        content(isHovered).onHover { isHovered = $0 }
    }
}

/// 白い面に、項目を縦に並べる。
struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .font(.system(size: 13))
            .background(Palette.card)
            .clipShape(RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Palette.line))
    }
}

struct Row<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 14) {
            Text(title)
            Spacer(minLength: 0)
            content
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }
}

struct Separator: View {
    var body: some View { Palette.line.frame(height: 1) }
}
