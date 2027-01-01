import AppKit

/// メニューバーに出す猫の耳。アプリのアイコン（Resources/AppIcon.svg）と同じ線。
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: CGSize(width: 22, height: 16), flipped: true) { _ in
            let path = NSBezierPath()
            path.move(to: CGPoint(x: 6, y: 19.5))
            path.line(to: CGPoint(x: 12, y: 19.5))
            path.curve(to: CGPoint(x: 16, y: 2), controlPoint1: CGPoint(x: 12.5, y: 13), controlPoint2: CGPoint(x: 13.5, y: 7))
            path.curve(to: CGPoint(x: 26.5, y: 11.5), controlPoint1: CGPoint(x: 20, y: 4), controlPoint2: CGPoint(x: 24, y: 7.5))
            path.curve(to: CGPoint(x: 37.5, y: 11.5), controlPoint1: CGPoint(x: 30, y: 10.7), controlPoint2: CGPoint(x: 34, y: 10.7))
            path.curve(to: CGPoint(x: 48, y: 2), controlPoint1: CGPoint(x: 40, y: 7.5), controlPoint2: CGPoint(x: 44, y: 4))
            path.curve(to: CGPoint(x: 52, y: 19.5), controlPoint1: CGPoint(x: 50.5, y: 7), controlPoint2: CGPoint(x: 51.5, y: 13))
            path.line(to: CGPoint(x: 58, y: 19.5))

            let scale = 22.0 / 52
            path.transform(using: AffineTransform(translationByX: -6, byY: -10.75))
            path.transform(using: AffineTransform(scale: scale))
            path.transform(using: AffineTransform(translationByX: 0, byY: 8))
            path.lineWidth = 1.4
            path.lineJoinStyle = .round
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        // 明るいメニューバーでも暗いメニューバーでも見える色に、OS が塗る
        image.isTemplate = true
        image.accessibilityDescription = "Nekote"
        return image
    }()
}
