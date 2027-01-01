import CoreGraphics

/// 部品のどの角に、ラベルを置くか。
public enum LabelPosition: String, Codable, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight

    /// 角から外へはみ出す割合。半分より小さくして、隣の部品のラベルに見えないようにする。
    private static let overhang: CGFloat = 1 / 3

    private var isLeft: Bool { self == .topLeft || self == .bottomLeft }
    private var isTop: Bool { self == .topLeft || self == .topRight }

    public func place(_ size: CGSize, on frame: CGRect) -> CGRect {
        let (outX, outY) = (size.width * Self.overhang, size.height * Self.overhang)
        return CGRect(x: isLeft ? frame.minX - outX : frame.maxX - size.width + outX,
                      y: isTop ? frame.minY - outY : frame.maxY - size.height + outY,
                      width: size.width, height: size.height)
    }

    /// まとめて置く。画面からはみ出さず、ほかのラベルに重なるときは、部品の内側へずらす。
    public func place(_ sizes: [CGSize], on frames: [CGRect], in bounds: CGRect) -> [CGRect] {
        var boxes = Array(repeating: CGRect.zero, count: frames.count)
        var placed: [CGRect] = []
        // 小さな部品はずらす余地がないので、先に置く
        let order = frames.indices.sorted {
            (frames[$0].width * frames[$0].height, $0) < (frames[$1].width * frames[$1].height, $1)
        }
        for index in order {
            let first = Self.fit(place(sizes[index], on: frames[index]), in: bounds)
            var box = first
            while let other = placed.first(where: { $0.insetBy(dx: 1, dy: 1).intersects(box) }) {
                box.origin.x = isLeft ? other.maxX : other.minX - box.width
                guard frames[index].minX <= box.midX, box.midX <= frames[index].maxX, bounds.contains(box) else {
                    box = first
                    break
                }
            }
            boxes[index] = box
            placed.append(box)
        }
        return boxes
    }

    private static func fit(_ box: CGRect, in bounds: CGRect) -> CGRect {
        CGRect(x: max(min(box.minX, bounds.maxX - box.width), bounds.minX),
               y: max(min(box.minY, bounds.maxY - box.height), bounds.minY),
               width: box.width, height: box.height).integral
    }
}
