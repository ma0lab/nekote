import NekoteCore
import SwiftUI

struct LettersPage: View {
    @ObservedObject var model: SettingsModel
    /// カスタムで選んでいる途中の文字。2文字そろうまでは、設定に入れない。
    @State private var draft: String?

    /// ラベルに使えるキー（Keys.letters）を、キーボードの並びで
    static let rows = ["1234567890", "QWERTYUIOP", "ASDFGHJKL;", "ZXCVBNM,./"]

    private var preset: LabelPreset { draft == nil ? model.config.preset : .custom }
    private var characters: String { draft ?? model.config.labelCharacters.uppercased() }

    var body: some View {
        Card {
            VStack(spacing: 18) {
                Picker("", selection: Binding { preset } set: { choose($0) }) {
                    Text(Language.text("Recommended", "おすすめ")).tag(LabelPreset.recommended)
                    Text(Language.text("Home row", "中段だけ")).tag(LabelPreset.homeRow)
                    Text(Language.text("Custom", "カスタム")).tag(LabelPreset.custom)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 340)

                keyboard

                HStack {
                    Text(note).font(.system(size: 12)).foregroundStyle(Palette.quiet)
                    Spacer()
                    if preset == .custom {
                        Button(Language.text("Start over", "選び直す")) { draft = "" }.disabled(characters.isEmpty)
                    }
                }
                .frame(height: 24)
            }
            .padding(18)
        }
        // 手で直したファイルを、古い draft で上書きしない
        .onChange(of: model.config.labelCharacters) { _, new in
            if draft != new.uppercased() { draft = nil }
        }
    }

    private var keyboard: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(zip(Self.rows, [0.0, 16, 27, 50])), id: \.0) { row, indent in
                HStack(spacing: 6) {
                    ForEach(Array(row), id: \.self) { letter in
                        KeyCap(letter: letter, order: order(of: letter), isEditable: preset == .custom) { toggle(letter) }
                    }
                }
                .padding(.leading, indent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var note: String {
        guard preset == .custom else {
            return Language.text("Lower numbers get the shorter labels", "数字の小さいキーほど、短いラベルに使います")
        }
        guard characters.count > 1 else {
            return Language.text("Pick two keys or more", "キーを2つ以上、クリックして選んでください")
        }
        return Language.text("Click keys to pick them. The first ones get the shorter labels",
                             "キーをクリックして選びます。先に選んだキーほど、短いラベルに使います")
    }

    private func order(of letter: Character) -> Int? {
        characters.firstIndex(of: letter).map { characters.distance(from: characters.startIndex, to: $0) + 1 }
    }

    private func choose(_ preset: LabelPreset) {
        if let characters = preset.characters {
            draft = nil
            model.update { $0.labelCharacters = characters }
        } else {
            set(model.lastCustom ?? characters)
        }
    }

    private func toggle(_ letter: Character) {
        // クリックを止めていても、キーボードや読み上げからは押せる
        guard preset == .custom else { return }
        set(characters.contains(letter) ? characters.filter { $0 != letter } : characters + String(letter))
    }

    private func set(_ characters: String) {
        draft = characters
        guard Config.isValid(labelCharacters: characters) else { return }
        model.lastCustom = characters
        model.update { $0.labelCharacters = characters }
    }
}

private struct KeyCap: View {
    let letter: Character
    let order: Int?
    let isEditable: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(order == nil ? Palette.card : Color(red: 1, green: 0.835, blue: 0.29))
                RoundedRectangle(cornerRadius: 8).strokeBorder(order == nil ? Palette.key : Color(red: 0.85, green: 0.67, blue: 0.13))
                Text(String(letter))
                    .font(.system(size: 16, weight: order == nil ? .light : .medium))
                    .offset(x: order == nil ? 0 : -4, y: order == nil ? 0 : 4)
                if letter == "F" || letter == "J" {
                    Capsule().frame(width: 11, height: 1.5).opacity(0.45)
                        .offset(x: order == nil ? 0 : -4, y: 15)
                }
                if let order {
                    Text("\(order)")
                        .font(.system(size: 10, weight: .medium))
                        .opacity(0.6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(.top, 3)
                        .padding(.trailing, 5)
                }
            }
            // 選んだキーは、いつも黄色の上に濃い文字
            .foregroundStyle(order == nil ? (isEditable ? Palette.ink : Palette.quiet) : Color(white: 0.12))
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(isEditable)
        .accessibilityLabel(String(letter))
        .accessibilityValue(order.map(String.init) ?? "")
        .accessibilityAddTraits(order == nil ? [] : .isSelected)
    }
}
