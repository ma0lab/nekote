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

    /// スクロールする所。見つかった所を合わせてもウィンドウの1/3に満たなければ、本文が読めていないとみて、ウィンドウを使う。
    public static func scrollArea(_ areas: [CGRect], window: CGRect?) -> CGRect? {
        guard let widest = widest(areas) else { return window }
        guard let window else { return widest }
        let found = areas.reduce(widest) { $0.union($1) }
        return found.area * 3 < window.area ? window : widest
    }

    /// いちばん広く見えている画面に収まる部分。どの画面にも見えていなければ nil。
    public static func visiblePart(of frame: CGRect, on screens: [CGRect]) -> CGRect? {
        widest(screens.map { $0.intersection(frame) }.filter { !$0.isEmpty })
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
}
