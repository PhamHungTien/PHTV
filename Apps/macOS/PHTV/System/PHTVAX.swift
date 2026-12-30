//
//  PHTVAX.swift
//  PHTV
//
//  Reads what other apps say about their windows and fields.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import ApplicationServices

/// A read goes to the other app and waits for its answer while the key that
/// asked for it is held back. So ask as seldom as possible, and for everything
/// about an element at once.
enum PHTVAX {
    /// Without a limit a busy app holds the key for the 6 seconds that are the
    /// default, and macOS switches the event tap off.
    static let keyTimeout: Float = 0.05

    // MARK: - What has the focus

    /// - Parameter timeout: applies to every element that has none of its own.
    private static func systemWide(timeout: Float) -> AXUIElement? {
        let element = AXUIElementCreateSystemWide()
        guard PHTVAXQueryGate.canQuery(element) else { return nil }
        _ = AXUIElementSetMessagingTimeout(element, timeout)
        return element
    }

    static func focusedElement(timeout: Float = keyTimeout) -> AXUIElement? {
        guard let system = systemWide(timeout: timeout) else { return nil }
        // A longer wait for one read is not for those that follow.
        defer { if timeout != keyTimeout { _ = AXUIElementSetMessagingTimeout(system, keyTimeout) } }
        return element(system, kAXFocusedUIElementAttribute)
    }

    static func focusedWindow() -> AXUIElement? {
        systemWide(timeout: keyTimeout)
            .flatMap { element($0, kAXFocusedApplicationAttribute) }
            .flatMap { element($0, kAXFocusedWindowAttribute) }
    }

    static func pid(of element: AXUIElement) -> pid_t {
        var pid: pid_t = 0
        return AXUIElementGetPid(element, &pid) == .success ? pid : 0
    }

    // MARK: - One attribute

    static func value(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        // Never PHTV's own windows, see PHTVAXQueryGate.
        guard PHTVAXQueryGate.canQuery(element) else { return nil }
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    static func string(_ element: AXUIElement, _ attribute: String) -> String? { value(element, attribute) as? String }

    static func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? { asElement(value(element, attribute)) }

    static func range(_ element: AXUIElement, _ attribute: String) -> CFRange? {
        guard let value = value(element, attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        return AXValueGetValue(unsafeDowncast(value, to: AXValue.self), .cfRange, &range) ? range : nil
    }

    static func set(_ element: AXUIElement, _ attribute: String, to range: CFRange) -> Bool {
        var range = range
        guard let value = AXValueCreate(.cfRange, &range) else { return false }
        return AXUIElementSetAttributeValue(element, attribute as CFString, value) == .success
    }

    // MARK: - Several at once

    /// What an element says about itself, read in one go.
    struct Attributes {
        fileprivate var values: [String: CFTypeRef] = [:]

        subscript(attribute: String) -> String? {
            if let url = values[attribute] as? URL { return url.absoluteString }
            return values[attribute] as? String
        }

        var parent: AXUIElement? { PHTVAX.asElement(values[kAXParentAttribute]) }
    }

    static func read(_ element: AXUIElement, _ attributes: [String]) -> Attributes {
        guard PHTVAXQueryGate.canQuery(element) else { return Attributes() }
        var copy: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, attributes as CFArray, [], &copy) == .success,
              let values = copy as? [CFTypeRef], values.count == attributes.count else { return Attributes() }
        // What an element does not have comes back as an error in its place.
        return Attributes(values: Dictionary(zip(attributes, values)) { first, _ in first })
    }

    /// Goes from an element up through everything it is in, until `isFound`.
    static func firstAncestor(
        of element: AXUIElement, depth: Int, reading attributes: [String], where isFound: (Attributes) -> Bool
    ) -> Bool {
        var current: AXUIElement? = element
        for _ in 0..<depth {
            guard let element = current else { return false }
            let found = read(element, attributes + [kAXParentAttribute])
            if isFound(found) { return true }
            current = found.parent
        }
        return false
    }

    private static func asElement(_ value: CFTypeRef?) -> AXUIElement? {
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }
}
