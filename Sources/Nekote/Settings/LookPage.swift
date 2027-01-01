import AppKit
import NekoteCore
import SwiftUI

struct LookPage: View {
    @ObservedObject var model: SettingsModel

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
                    color(Language.text("Text", "文字の色"), \.label.textColor)
                    Separator()
                    color(Language.text("Typed text", "打ち終わった文字の色"), \.label.typedColor)
                    Separator()
                    color(Language.text("Background", "背景の色"), \.label.backgroundColor)
                }
            }
            .frame(height: 179)
        }
    }

    private var size: Binding<Double> {
        Binding { label.fontSize } set: { value in model.update { $0.label.fontSize = value.rounded() } }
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
        VStack(alignment: .leading, spacing: 16) {
            sample("", "F", Language.text("Back", "戻る"))
            sample("V", "J", Language.text("Share", "共有"))
            sample("", "K", Language.text("Search", "検索"))
        }
        .padding(.leading, 30)
        .frame(width: 170, height: 179, alignment: .leading)
        .background(Palette.window)
        .clipped()
        .accessibilityHidden(true)
    }

    /// 画面に出るラベル（Overlay）と同じ形
    private func sample(_ typed: String, _ rest: String, _ name: String) -> some View {
        HStack(spacing: 8) {
            (Text(typed).foregroundColor(Color(nsColor: NSColor(hex: label.typedColor)))
                + Text(rest).foregroundColor(Color(nsColor: NSColor(hex: label.textColor))))
                .font(.system(size: label.fontSize, weight: .bold, design: .monospaced))
                .padding(.horizontal, LabelShape.paddingX)
                .padding(.vertical, LabelShape.paddingY)
                .background(Color(nsColor: NSColor(hex: label.backgroundColor)), in: RoundedRectangle(cornerRadius: LabelShape.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: LabelShape.cornerRadius)
                    .strokeBorder(Color(nsColor: NSColor(hex: label.textColor)).opacity(LabelShape.borderOpacity)))
                .fixedSize()
            Text(name).foregroundStyle(Palette.quiet).fixedSize()
        }
    }
}
