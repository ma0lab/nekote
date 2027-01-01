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
