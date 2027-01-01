import CoreGraphics

/// アプリが「押せる」と申告した部品。入れ物が先、中身が後に並ぶ。
public struct Candidate: Equatable {
    public enum Kind {
        /// ボタンやリンクなど、役割だけで押せると分かるもの
        case control
        /// 文字を入れる欄。中に候補の一覧や絵を持つことがある
        case input
        /// スイッチやスライダーなど、設定の行に1つ置かれるもの
        case setting
        /// 一覧の行
        case row
        case cell
        /// 枠
        case group
        /// 文字や絵
        case content
    }

    public var kind: Kind
    /// 見えている範囲
    public var frame: CGRect
    /// 隠れている分も含めた大きさ
    public var size: CGSize
    /// 自分を囲む部品のうち、いちばん内側のもの
    public var parent: Int?
    /// 無効なものや、ほとんど隠れているものは false。囲む部品を見分けるために、外さずに渡す。
    public var isUsable: Bool
    public var isFocusable: Bool
    public var childCount: Int

    public init(kind: Kind, frame: CGRect, size: CGSize? = nil, parent: Int? = nil,
                isUsable: Bool = true, isFocusable: Bool = false, childCount: Int = 0) {
        self.kind = kind
        self.frame = frame
        self.size = size ?? frame.size
        self.parent = parent
        self.isUsable = isUsable
        self.isFocusable = isFocusable
        self.childCount = childCount
    }
}

public enum Targets {
    /// これより細いものは、スクロールの端に隠れた部品や、ドラッグ用のすき間とみなす。
    private static let minimumSide: CGFloat = 8
    /// もともと細い部品は、長い辺がこれ以上のときだけ、細さで外す。1文字のリンクなどの短い部品を残すため。
    private static let minimumThinLength: CGFloat = 24
    /// 一部が切れた部品は、切れた向きの長さが、これと元の半分のどちらにも足りなければ、隠れているとみなす。
    private static let minimumShownSide: CGFloat = 12
    /// キーボードで選べない枠は、高さがこれ以下なら、幅が広くても、行とみなして残す。
    private static let maximumLineHeight: CGFloat = 60
    /// キーボードで選べない枠では、縦と横の上限。選べる枠とセルでは、高さだけの上限。超えるものは、文章などの入れ物とみなす。
    private static let maximumCardSide: CGFloat = 300

    /// 押しても何も起きないものと、同じものを二重に指すものを除いて、残すものの番号を返す。
    public static func select(_ candidates: [Candidate]) -> [Int] {
        var insideControl = Array(repeating: false, count: candidates.count)
        var holdsTarget = insideControl
        /// 中のボタンやスイッチが、行の役目を持つ行
        var isReplaced = insideControl
        var cellCount = Array(repeating: 0, count: candidates.count)
        var row = [Int?](repeating: nil, count: candidates.count)

        for (index, candidate) in candidates.enumerated() {
            guard let parent = candidate.parent else { continue }
            let kind = candidates[parent].kind
            // 使えない文字や絵は、枠の代わりに押せない。見えないスイッチも同じ
            let isInSight = min(candidate.frame.width, candidate.frame.height) > 2
            if candidate.isUsable || candidate.kind != .content && isInSight { holdsTarget[parent] = true }
            insideControl[index] = insideControl[parent] || kind == .control || kind == .setting
            row[index] = kind == .row ? parent : row[parent]
            guard let row = row[index] else { continue }
            if candidate.kind == .cell { cellCount[row] += 1 }
            if candidate.kind == .setting || candidate.kind == .control && isRowButton(candidate.frame, in: candidates[row].frame) {
                isReplaced[row] = true
            }
        }

        return candidates.indices.filter { index in
            let candidate = candidates[index]
            guard candidate.isUsable else { return false }
            switch candidate.kind {
            case .control, .input, .setting:
                return true
            case .row:
                // カレンダーのように、セルを1つずつ押すもの
                if cellCount[index] > 1 { return false }
                return !(candidate.childCount == 1 && isReplaced[index] && cellCount[index] == 0)
            case .cell:
                if insideControl[index] { return false }
                if let row = row[index] { return cellCount[row] > 1 }
                return !holdsTarget[index] || isCard(candidate)
            case .content:
                return !insideControl[index]
            case .group:
                if insideControl[index] { return false }
                if holdsTarget[index] || candidate.isFocusable { return isCard(candidate) }
                return candidate.size.height <= maximumLineHeight
                    || max(candidate.size.width, candidate.size.height) <= maximumCardSide
            }
        }
    }

    /// スクロールなどで、端しか見えていないか。
    public static func isMostlyHidden(_ frame: CGRect, shown: CGRect, kind: Candidate.Kind) -> Bool {
        // 細いスライダーは、もともとの形。ほかの細長いものは、親に切られたあとの大きさを申告していることがある
        if kind != .setting, min(frame.width, frame.height) < minimumSide,
           max(frame.width, frame.height) >= minimumThinLength { return true }
        func isCut(_ full: CGFloat, _ shown: CGFloat) -> Bool {
            full - shown >= 0.5 && (shown < minimumSide || shown < min(full / 2, minimumShownSide))
        }
        return isCut(frame.width, shown.width) || isCut(frame.height, shown.height)
    }

    /// 中にボタンがあっても、それ自体を押せるもの。
    private static func isCard(_ candidate: Candidate) -> Bool {
        candidate.isFocusable && candidate.size.height <= maximumCardSide
    }

    /// システム設定の左の一覧のように、行の名前がボタンになっているか。開閉の三角や、右端の小さなボタンは違う。
    private static func isRowButton(_ button: CGRect, in row: CGRect) -> Bool {
        button.height >= row.height * 0.6 && button.width >= button.height * 1.5
            && button.minX <= row.minX + row.width / 4
    }
}
