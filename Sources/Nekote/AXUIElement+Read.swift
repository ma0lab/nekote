import ApplicationServices

extension AXUIElement {
    func read(_ attribute: String) -> (value: CFTypeRef?, error: AXError) {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(self, attribute as CFString, &value)
        return (error == .success ? value : nil, error)
    }

    func element(_ attribute: String) -> AXUIElement? {
        guard let value = read(attribute).value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    var children: [AXUIElement] { read(kAXChildrenAttribute).value as? [AXUIElement] ?? [] }

    var role: String? { read(kAXRoleAttribute).value as? String }
}
