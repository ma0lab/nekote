import AppKit
import NekoteCore
import SwiftUI

struct HotkeyPage: View {
    @ObservedObject var model: SettingsModel
    /// 組み合わせを選んだだけで、まだキーを押していない
    @State private var isChoosing = false

    private var trigger: Trigger? { Trigger(model.config.hotkey) }

    private var usesCombination: Bool {
        if case .combination = trigger { return true }
        return isChoosing
    }

    var body: some View {
        Card {
            Row(title: Language.text("How", "押し方")) {
                Picker("", selection: Binding { usesCombination } set: { choose(combination: $0) }) {
                    Text(Language.text("Press twice", "2回押す")).tag(false)
                    Text(Language.text("Combination", "組み合わせ")).tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)
            }
            Separator()
            Row(title: Language.text("Key", "キー")) {
                if usesCombination {
                    Recorder(hotkey: combination) { set(.combination($0)) }
                } else {
                    Picker("", selection: Binding { model.lastDoubleTap } set: { set(.doubleTap($0)) }) {
                        ForEach(ModifierKey.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
        if let problem = model.hotkeyProblem {
            Text(problem).font(.system(size: 12))
        }
    }

    private var combination: Hotkey? {
        if case .combination(let hotkey) = trigger { return hotkey }
        return nil
    }

    private func choose(combination: Bool) {
        if !combination {
            set(.doubleTap(model.lastDoubleTap))
        } else if let hotkey = model.lastCombination {
            set(.combination(hotkey))
        } else {
            isChoosing = true
        }
    }

    private func set(_ trigger: Trigger) {
        isChoosing = false
        model.update { $0.hotkey = trigger.text }
    }
}

/// 実際に押したキーの組み合わせを登録する。
private struct Recorder: View {
    let hotkey: Hotkey?
    let onRecord: (Hotkey) -> Void
    @State private var monitor: Any?

    var body: some View {
        Button { monitor == nil ? start() : stop() } label: {
            Text(label).frame(minWidth: 110)
        }
        .onDisappear(perform: stop)
    }

    private var label: String {
        if monitor != nil { return Language.text("Press the keys…", "キーを押してください…") }
        return hotkey?.symbols ?? Language.text("Click to set", "クリックして登録")
    }

    private func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let modifiers = Hotkey.Modifiers(event.modifierFlags)
            // ⌘W は登録せず、窓を閉じる操作として通す
            if modifiers == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
                stop()
                return event
            }
            if event.keyCode == Keys.escape {
                stop()
            } else if let hotkey = Hotkey(keyCode: event.keyCode, modifiers: modifiers) {
                stop()
                onRecord(hotkey)
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}
