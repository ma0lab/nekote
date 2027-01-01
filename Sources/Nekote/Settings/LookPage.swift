import AppKit
import NekoteCore
import SwiftUI

struct LookPage: View {
    @ObservedObject var model: SettingsModel

    private let height: CGFloat = 224
    private var label: Config.Label { model.config.label }

    var body: some View {
        Card {
            HStack(spacing: 0) {
                preview
                Palette.line.frame(width: 1)
                VStack(spacing: 0) {
                    Row(title: Language.text("Size", "大きさ")) {
                        Slider(value: size, in: Config.Label.fontSizes)
                            .frame(width: 210)
                            .accessibilityLabel(Language.text("Size", "大きさ"))
                        Text("\(Int(label.fontSize))")
                            .monospacedDigit()
                            .foregroundStyle(Palette.quiet)
                            .frame(width: 20, alignment: .trailing)
                    }
                    Separator()
                    Row(title: Language.text("Position", "位置")) { position }
                    Separator()
                    color(Language.text("Text", "文字の色"), \.label.textColor)
                    Separator()
                    color(Language.text("Typed text", "打ち終わった文字の色"), \.label.typedColor)
                    Separator()
                    color(Language.text("Background", "背景の色"), \.label.backgroundColor)
                }
            }
            .frame(height: height)
        }
    }

    private var size: Binding<Double> {
        Binding { label.fontSize } set: { value in model.update { $0.label.fontSize = value.rounded() } }
    }

    private var position: some View {
        Picker(Language.text("Position", "位置"), selection: Binding {
            label.position
        } set: { value in
            model.update { $0.label.position = value }
        }) {
            ForEach(LabelPosition.allCases, id: \.self) { Text($0.name).tag($0) }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
    }

    private func color(_ title: String, _ path: WritableKeyPath<Config, String>) -> some View {
        Row(title: title) {
            ColorPicker(title, selection: Binding {
                Color(nsColor: NSColor(hex: model.config[keyPath: path]))
            } set: { color in
                guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
                let hex = RGB(red: rgb.redComponent, green: rgb.greenComponent, blue: rgb.blueComponent).hex
                model.update { $0[keyPath: path] = hex }
            }, supportsOpacity: false)
            .labelsHidden()
        }
    }

    private var preview: some View {
        // 大きなラベルは、隣の見本に重なるので、1つだけ見せる
        let isLarge = label.fontSize > 36
        return VStack(spacing: 22) {
            if !isLarge { sample("", "F", Language.text("Back", "戻る")) }
            sample("V", "J", Language.text("Share", "共有"))
            if !isLarge { sample("", "K", Language.text("Search", "検索")) }
        }
        .frame(width: 170, height: height)
        .background(Palette.window)
        .clipped()
        .accessibilityHidden(true)
    }

    /// 画面に出るラベル（Overlay）と同じ形と位置
    private func sample(_ typed: String, _ rest: String, _ name: String) -> some View {
        let button = CGSize(width: 96, height: 32)
        let box = label.position.place(LabelShape.size(of: typed + rest, font: LabelShape.font(size: label.fontSize)),
                                       on: CGRect(origin: .zero, size: button))
        return Text(name)
            .foregroundStyle(Palette.quiet)
            .frame(width: button.width, height: button.height)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.line))
            .overlay(alignment: .topLeading) {
                (Text(typed).foregroundColor(Color(nsColor: NSColor(hex: label.typedColor)))
                    + Text(rest).foregroundColor(Color(nsColor: NSColor(hex: label.textColor))))
                    .font(Font(LabelShape.font(size: label.fontSize)))
                    .fixedSize()
                    .frame(width: box.width, height: box.height)
                    .background(Color(nsColor: NSColor(hex: label.backgroundColor)),
                                in: RoundedRectangle(cornerRadius: LabelShape.cornerRadius))
                    .overlay(RoundedRectangle(cornerRadius: LabelShape.cornerRadius)
                        .strokeBorder(Color(nsColor: NSColor(hex: label.textColor)).opacity(LabelShape.borderOpacity)))
                    .offset(x: box.minX, y: box.minY)
            }
    }
}

private extension LabelPosition {
    var name: String {
        switch self {
        case .topLeft: Language.text("Top left", "左上")
        case .topRight: Language.text("Top right", "右上")
        case .bottomLeft: Language.text("Bottom left", "左下")
        case .bottomRight: Language.text("Bottom right", "右下")
        }
    }
}
