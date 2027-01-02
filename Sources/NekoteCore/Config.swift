import Foundation

/// 設定ファイルの中身。書かれていない項目は、既定の値になる。
public struct Config: Equatable {
    public struct Label: Codable, Equatable {
        public static let fontSizes = 6.0...60
        public var fontSize: Double = 12
        public var textColor = "#1C1C1E"
        public var typedColor = "#B08A2E"
        public var backgroundColor = "#FFD54A"
        public var position = LabelPosition.topLeft
    }

    public var hotkey = "double rightcmd"
    public var labelCharacters = LabelPreset.recommended.characters!
    public var label = Label()
    public var excludedApps: [String] = []

    public init() {}

    public struct Invalid: Error, Equatable {
        public let message: String
        public init(message: String) { self.message = message }
    }

    public static func parse(_ data: Data) throws -> Config {
        let config: Config
        do {
            config = try JSONDecoder().decode(Config.self, from: data)
        } catch let error as Invalid {
            throw error
        } catch {
            throw Invalid(message: Language.text("The settings file isn't valid JSON", "設定ファイルの書き方が正しくありません"))
        }
        try config.validate()
        return config
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    public var characters: [Character] { Array(labelCharacters.uppercased()) }

    /// ⌘ と一緒に打っても、ラベルの文字か、パレットを開く「/」とみなすキー。
    public var commandKeys: Set<UInt16> {
        withoutHotkey(Keys.slashes.union(characters.compactMap { Keys.letters[$0] }))
    }

    /// パレットを出している間に、⌘ と一緒に打っても受け取るキー。
    /// ⌘ を押したまま開いて、離すのが遅れても、⌘Q や ⌘↓ がアプリに届かないように、離すまでは、使うキーを全部受け取る。
    public func paletteKeys(isHoldingCommand: Bool) -> Set<UInt16> {
        guard isHoldingCommand else { return withoutHotkey(Keys.returns.union(Keys.digits)) }
        return withoutHotkey(Keys.returns.union(Keys.letters.values).union(Keys.slashes).union([Keys.up, Keys.down]))
    }

    /// 起動キーは、ラベルやパレットを閉じられるように除く。
    private func withoutHotkey(_ keys: Set<UInt16>) -> Set<UInt16> {
        guard case .combination(let key) = Trigger(hotkey), key.modifiers == .command else { return keys }
        return keys.subtracting([key.keyCode])
    }

    private func validate() throws {
        guard Trigger(hotkey) != nil else {
            throw Invalid(message: Language.text("Invalid hotkey: \(hotkey)", "hotkey が正しくありません: \(hotkey)"))
        }
        guard Self.isValid(labelCharacters: labelCharacters) else {
            throw Invalid(message: Language.text(
                "labelCharacters needs two or more different letters or digits",
                "labelCharacters は、重複のない英数字を2文字以上にしてください"))
        }
        guard Label.fontSizes.contains(label.fontSize) else {
            throw Invalid(message: Language.text("label.fontSize must be 6 to 60", "label.fontSize は 6〜60 にしてください"))
        }
        for color in [label.textColor, label.typedColor, label.backgroundColor]
        where RGB(hex: color) == nil {
            throw Invalid(message: Language.text("Write colors as #RRGGBB: \(color)", "色は #RRGGBB で書いてください: \(color)"))
        }
    }
}

extension Config: Codable {
    enum CodingKeys: String, CodingKey {
        case hotkey, labelCharacters, label, excludedApps
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        hotkey = try values.decodeIfPresent(String.self, forKey: .hotkey) ?? hotkey
        labelCharacters = try values.decodeIfPresent(String.self, forKey: .labelCharacters) ?? labelCharacters
        label = try values.decodeIfPresent(Label.self, forKey: .label) ?? label
        excludedApps = try values.decodeIfPresent([String].self, forKey: .excludedApps) ?? excludedApps
    }
}

extension Config.Label {
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        fontSize = try values.decodeIfPresent(Double.self, forKey: .fontSize) ?? fontSize
        textColor = try values.decodeIfPresent(String.self, forKey: .textColor) ?? textColor
        typedColor = try values.decodeIfPresent(String.self, forKey: .typedColor) ?? typedColor
        backgroundColor = try values.decodeIfPresent(String.self, forKey: .backgroundColor) ?? backgroundColor
        if let name = try values.decodeIfPresent(String.self, forKey: .position) {
            guard let position = LabelPosition(rawValue: name) else {
                let names = LabelPosition.allCases.map(\.rawValue).joined(separator: ", ")
                throw Config.Invalid(message: Language.text(
                    "label.position must be one of \(names)", "label.position は \(names) のどれかにしてください"))
            }
            self.position = position
        }
    }
}

public struct RGB: Equatable {
    public let red, green, blue: Double

    public init?(hex: String) {
        guard hex.count == 7, hex.hasPrefix("#"),
              hex.dropFirst().allSatisfy(\.isHexDigit),
              let value = Int(hex.dropFirst(), radix: 16) else { return nil }
        red = Double(value >> 16 & 0xFF) / 255
        green = Double(value >> 8 & 0xFF) / 255
        blue = Double(value & 0xFF) / 255
    }

    public init(red: Double, green: Double, blue: Double) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
    }

    public var hex: String {
        "#" + [red, green, blue].map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
    }
}
