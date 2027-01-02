import CoreGraphics

/// 座標は、主画面の左上を原点とし、下へ増える（アクセシビリティ API と同じ）。
public enum Layout {
    /// 中心がほぼ同じ部品（リンクの中のボタンなど）を1つにまとめ、上から下、左から右に並べる。
    public static func arrange(_ frames: [CGRect], tolerance: CGFloat = 6) -> [Int] {
        var kept: [Int] = []
        var cells: [Cell: [Int]] = [:]
        for (index, frame) in frames.enumerated() {
            let cell = Cell(frame, size: tolerance)
            let isDuplicate = cell.neighbors.contains { neighbor in
                (cells[neighbor] ?? []).contains {
                    abs(frames[$0].midX - frame.midX) < tolerance && abs(frames[$0].midY - frame.midY) < tolerance
                }
            }
            if isDuplicate { continue }
            cells[cell, default: []].append(index)
            kept.append(index)
        }
        return kept.sorted {
            let (a, b) = (frames[$0], frames[$1])
            return (a.minY, a.minX, $0) < (b.minY, b.minX, $1)
        }
    }

    /// パレットを置く所。画面の上のほうの中央に置き、選んでいる部品を隠すときは、左、右、下の順に空いている所へ移す。
    /// others は、できれば隠したくない部品。
    public static func palette(
        _ size: CGSize, avoiding selected: CGRect?, others: [CGRect] = [], on screen: CGRect
    ) -> CGRect {
        let margin: CGFloat = 24
        let center = screen.midX - size.width / 2, bottom = screen.maxY - margin - size.height
        // 打つ欄が動かないように、上の端をそろえる
        let top = max(min(screen.minY + screen.height * 0.18, bottom), screen.minY + margin)
        let places = [
            (center, top), (screen.minX + margin, top), (screen.maxX - margin - size.width, top), (center, bottom),
        ].map { CGRect(origin: CGPoint(x: $0.0, y: $0.1), size: size) }
        func hidden(_ place: CGRect) -> (Int, Int) {
            (selected?.intersects(place) == true ? 1 : 0, others.count { $0.intersects(place) })
        }
        return places.min { hidden($0) < hidden($1) } ?? places[0]
    }

    /// スクロールする所を、左右の一覧を除く前の広さの順に並べる。
    public static func scrollAreas(_ found: [CGRect], window: CGRect?) -> [CGRect] {
        let usable = found.filter(\.isUsable)
        var areas = distinct(usable.isEmpty && window == nil ? found : usable)
        // 見つかった所を合わせてもウィンドウの1/3に満たなければ、本文が読めていないとみて、ウィンドウも使う
        if let window, usable.reduce(CGRect.null, { $0.union($1) }).area * 3 < window.area { areas.append(window) }
        // 除いたあとの広さで並べると、狭い本文が一覧のあとになる
        return areas.sorted { $0.area > $1.area }.compactMap { withoutSides($0, areas) }
    }

    /// ほかの所の中にある低いもの（広告や見出しなど）を外し、ほぼ同じ範囲は狭いほうだけを残す。
    private static func distinct(_ areas: [CGRect]) -> [CGRect] {
        let tall = areas.filter { area in !areas.contains { $0.mostlyContains(area) && area.height * 2 < $0.height } }
        // 外したものとは比べない。比べると、全部が外れることがある
        return tall.sorted { $0.area < $1.area }.reduce(into: []) { kept, area in
            if !kept.contains(where: { $0.intersection(area).area >= $0.union(area).area * 0.7 }) { kept.append(area) }
        }
    }

    /// 中の左右の端にある一覧を除いた、残りの範囲。残りがほかの所で埋まっていれば nil。
    private static func withoutSides(_ area: CGRect, _ others: [CGRect]) -> CGRect? {
        let smaller = others.filter { $0.area < area.area }
        let gap: CGFloat = 20, narrowest: CGFloat = 160
        let sides = smaller.filter { $0.height * 2 >= area.height && area.mostlyContains($0) }
        var left = area.minX, right = area.maxX
        for side in sides.sorted(by: { $0.minX < $1.minX })
        where side.minX - left < gap && right - side.maxX >= narrowest {
            left = max(left, side.maxX)
        }
        for side in sides.sorted(by: { $0.maxX > $1.maxX })
        where right - side.maxX < gap && side.minX - left >= narrowest {
            right = min(right, side.minX)
        }
        let rest = CGRect(x: left, y: area.minY, width: right - left, height: area.height)
        // 重なった所を二度数えないように、ほかの所の中にあるものは数えない
        let inside = smaller.filter { inner in !smaller.contains { $0.area > inner.area && $0.mostlyContains(inner) } }
            .map { $0.intersection(rest) }.filter { !$0.isEmpty }
        // 見出しなどの分だけ、中の列より高いことがあるので、列のある高さの中だけで比べる
        let height = inside.reduce(CGRect.null) { $0.union($1) }.height
        let isFilled = height >= rest.height * 0.6 && inside.reduce(0) { $0 + $1.area } >= rest.width * height * 0.9
        return isFilled ? nil : rest
    }

    /// 半分より多くが、1つの画面に見えている。
    public static func isMostlyVisible(_ frame: CGRect, on screens: [CGRect]) -> Bool {
        screens.contains { $0.intersection(frame).area * 2 > frame.area }
    }

    /// 隠れている Dock を出すための、ポインタの行き先。画面の中に見えていれば nil。
    /// Dock の真上に置くと、その近くのアイコンが大きくなって動くので、端をずらす。画面の角は、ほかの機能が動くので避ける。
    public static func dockEdge(for dock: CGRect, on screens: [CGRect]) -> CGPoint? {
        guard !isMostlyVisible(dock, on: screens) else { return nil }
        /// along は、端に沿った向きでの Dock の範囲。limits は、画面の範囲。
        func beside(_ along: ClosedRange<CGFloat>, _ limits: ClosedRange<CGFloat>) -> CGFloat {
            let gap: CGFloat = 10
            if along.lowerBound - gap * 2 >= limits.lowerBound { return along.lowerBound - gap }
            if along.upperBound + gap * 2 <= limits.upperBound { return along.upperBound + gap }
            return (along.lowerBound + along.upperBound) / 2
        }
        let edges = screens.flatMap { screen -> [(distance: CGFloat, point: CGPoint)] in
            let isBelow = screen.minX...screen.maxX ~= dock.midX, isBeside = screen.minY...screen.maxY ~= dock.midY
            let x = beside(dock.minX...dock.maxX, screen.minX...screen.maxX)
            let y = beside(dock.minY...dock.maxY, screen.minY...screen.maxY)
            return (isBelow ? [(abs(dock.minY - screen.maxY), CGPoint(x: x, y: screen.maxY - 1))] : [])
                + (isBeside ? [(abs(dock.maxX - screen.minX), CGPoint(x: screen.minX, y: y)),
                               (abs(dock.minX - screen.maxX), CGPoint(x: screen.maxX - 1, y: y))] : [])
        }
        return edges.min { $0.distance < $1.distance }?.point
    }

    /// いちばん広く見えている画面に収まる部分。どの画面にも見えていなければ nil。
    public static func visiblePart(of frame: CGRect, on screens: [CGRect]) -> CGRect? {
        widest(screens.map { $0.intersection(frame) }.filter { !$0.isEmpty })
    }

    /// 広く見えている画面に切り取る。並びは変えない。とても細くなった所は外すが、全部が細ければ残す。
    public static func visibleParts(of areas: [CGRect], on screens: [CGRect]) -> [CGRect] {
        let parts = areas.compactMap { visiblePart(of: $0, on: screens) }
        let usable = parts.filter(\.isUsable)
        return usable.isEmpty ? parts : usable
    }

    static func widest(_ frames: [CGRect]) -> CGRect? { frames.max { $0.area < $1.area } }

    private struct Cell: Hashable {
        let x, y: Int

        init(x: Int, y: Int) {
            self.x = x
            self.y = y
        }

        init(_ frame: CGRect, size: CGFloat) {
            self.init(x: Int((frame.midX / size).rounded(.down)), y: Int((frame.midY / size).rounded(.down)))
        }

        var neighbors: [Cell] {
            (-1...1).flatMap { dx in (-1...1).map { dy in Cell(x: x + dx, y: y + dy) } }
        }
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
    /// とても細い所は、選んでも使い道がない
    var isUsable: Bool { width >= 40 && height >= 40 }
    /// other のほとんどが、この中にある
    func mostlyContains(_ other: CGRect) -> Bool { intersection(other).area >= other.area * 0.9 }
}
