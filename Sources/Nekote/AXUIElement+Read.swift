import ApplicationServices

extension AXUIElement {
    func read(_ attribute: String) -> (value: CFTypeRef?, error: AXError) {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(self, attribute as CFString, &value)
        return (error == .success ? value : nil, error)
    }

    /// まとめて読む。値は attributes と同じ並びで、読めなかったものには、エラーを表す値が入る。
    func read(_ attributes: [String]) -> [AnyObject]? {
        var result: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(self, attributes as CFArray, [], &result) == .success,
              let values = result as? [AnyObject], values.count == attributes.count else { return nil }
        return values
    }

    func element(_ attribute: String) -> AXUIElement? {
        guard let value = read(attribute).value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    var children: [AXUIElement] { read(kAXChildrenAttribute).value as? [AXUIElement] ?? [] }

    var role: String? { read(kAXRoleAttribute).value as? String }

    /// この部品を持つアプリ
    var pid: pid_t {
        var pid: pid_t = 0
        AXUIElementGetPid(self, &pid)
        return pid
    }

    var frame: CGRect? {
        read([kAXPositionAttribute, kAXSizeAttribute]).flatMap { Self.frame(position: $0[0], size: $0[1]) }
    }

    static func frame(position: AnyObject, size: AnyObject) -> CGRect? {
        guard CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        return CGRect(origin: origin, size: extent)
    }
}
