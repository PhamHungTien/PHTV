//
//  PHTVTypingPlaceInspector.swift
//  PHTV
//
//  Finds out what kind of app and field the user is typing in.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import ApplicationServices
import Foundation

/// Tells PHTVStandInTypist where an input method may type. Only the kind of a
/// field is read, never what is in it.
@MainActor
enum PHTVTypingPlaceInspector {
    static func look() -> PHTVStandInTypist.Place {
        guard let front = NSWorkspace.shared.frontmostApplication else { return .init(app: .prompt) }
        let windows = PHTVScreenWindows.current(front: front.processIdentifier)
        guard !windows.showPrompt else { return .init(pid: front.processIdentifier, app: .prompt) }

        // A panel (Spotlight, Raycast) can have the keyboard while another app
        // stays in front.
        let focus = PHTVFocusedField.current(front: front)
        let owner = focus.flatMap { panelOwner(of: $0, front: front) }
        return .init(
            pid: front.processIdentifier,
            app: kind(of: owner ?? front),
            field: focus?.kind ?? .unknown,
            isDelicate: owner != nil || needsKeyboardAllTheTime(front.bundleIdentifier, isFullScreen: windows.frontIsFullScreen))
    }

    /// Online exams fill the screen and count every moment the page does not
    /// have the keyboard.
    static func needsKeyboardAllTheTime(_ bundleId: String?, isFullScreen: Bool) -> Bool {
        PHTVAppDetectionService.isKeyboardSensitiveApp(bundleId)
            || (isFullScreen && PHTVAppDetectionService.isBrowserApp(bundleId))
    }

    private static func panelOwner(of focus: PHTVFocusedField, front: NSRunningApplication) -> NSRunningApplication? {
        guard focus.pid != front.processIdentifier,
              let owner = NSRunningApplication(processIdentifier: focus.pid) else { return nil }
        // Web pages live in processes of their own.
        if owner.bundleIdentifier?.hasPrefix("com.apple.WebKit") == true { return nil }
        if let inside = owner.bundleURL?.path, let app = front.bundleURL?.path, inside.hasPrefix(app) { return nil }
        return owner
    }

    static func kind(of app: NSRunningApplication) -> PHTVStandInSituation.App {
        let bundleId = app.bundleIdentifier
        if PHTVAppDetectionService.isSystemPromptApp(bundleId) { return .prompt }
        if app.processIdentifier == getpid()
            || PHTVAppDetectionService.isTerminalApp(bundleId)
            || PHTVAppDetectionService.isVirtualMachineApp(bundleId)
            || PHTVAppDetectionService.isPasswordManagerApp(bundleId) {
            return .rawKeys
        }
        return PHTVChromiumApps.contains(app) ? .chromium : .ordinary
    }
}

/// Chromium hands no key of a password field to an input method, also while
/// the password is shown. Chrome, its relatives and every Electron app carry
/// it inside.
@MainActor
enum PHTVChromiumApps {
    private static var known: [URL: Bool] = [:]

    static func contains(_ app: NSRunningApplication) -> Bool {
        if PHTVAppDetectionService.isChromiumWebApp(app.bundleIdentifier) { return true }
        guard let bundle = app.bundleURL else { return false }
        if let answer = known[bundle] { return answer }
        let answer = hasChromium(inside: bundle)
        known[bundle] = answer
        return answer
    }

    static func hasChromium(inside bundle: URL) -> Bool {
        let folder = bundle.appendingPathComponent("Contents/Frameworks", isDirectory: true)
        let frameworks = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        if frameworks.contains("Electron Framework.framework") { return true }
        return frameworks.lazy.filter { $0.hasSuffix(".framework") }.contains { name in
            let helpers = folder.appendingPathComponent("\(name)/Versions/Current/Helpers", isDirectory: true)
            let apps = (try? FileManager.default.contentsOfDirectory(atPath: helpers.path)) ?? []
            return apps.contains { $0.hasSuffix("(Renderer).app") }
        }
    }
}

/// The windows on the screen, as macOS shows them to any app: who owns them
/// and where they are, nothing of their content.
@MainActor
struct PHTVScreenWindows {
    var showPrompt = false
    var frontIsFullScreen = false

    private static var prompts: [pid_t: Bool] = [:]

    static func current(front: pid_t) -> PHTVScreenWindows {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return PHTVScreenWindows()
        }
        let windows = list.compactMap(Window.init)
        if prompts.count > 500 { prompts.removeAll() }
        let showPrompt = windows.contains { window in
            guard window.frame.width >= 100, window.frame.height >= 60 else { return false }
            if let isPrompt = prompts[window.pid] { return isPrompt }
            let isPrompt = PHTVAppDetectionService.isSystemPromptApp(
                NSRunningApplication(processIdentifier: window.pid)?.bundleIdentifier)
            prompts[window.pid] = isPrompt
            return isPrompt
        }
        return PHTVScreenWindows(
            showPrompt: showPrompt,
            frontIsFullScreen: isFullScreen(front, windows: windows, screens: NSScreen.screens.map(\.frame.size)))
    }

    struct Window {
        var pid: pid_t
        var layer: Int
        var frame: CGRect

        init(pid: pid_t, layer: Int, frame: CGRect) {
            self.pid = pid
            self.layer = layer
            self.frame = frame
        }

        init?(_ info: [String: Any]) {
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
            self.init(pid: pid, layer: layer, frame: frame)
        }
    }

    /// No menu bar, and a window of the app from edge to edge. On a Mac with a
    /// camera housing it ends below that.
    static func isFullScreen(_ pid: pid_t, windows: [Window], screens: [CGSize]) -> Bool {
        let menuBarLayer = Int(CGWindowLevelForKey(.mainMenuWindow))
        guard !windows.contains(where: { $0.layer == menuBarLayer }) else { return false }
        return windows.contains { window in
            window.pid == pid && screens.contains { screen in
                window.frame.width >= screen.width && window.frame.height >= screen.height - 50
            }
        }
    }
}

/// The field that gets the keys, as Accessibility describes it. Nil where PHTV
/// may not ask, or the app does not say.
struct PHTVFocusedField {
    var pid: pid_t
    var kind: PHTVStandInSituation.Field

    @MainActor
    static func current(front: NSRunningApplication) -> PHTVFocusedField? {
        let everywhere = AXUIElementCreateSystemWide()
        guard PHTVAXQueryGate.canQuery(everywhere) else { return nil }
        // Every read shares this limit, so a busy app cannot hold PHTV up.
        _ = AXUIElementSetMessagingTimeout(everywhere, PHTVAccessibilityService.tapThreadTimeout)
        guard let element = focusedElement(of: everywhere)
            ?? focusedElement(of: AXUIElementCreateApplication(front.processIdentifier)) else { return nil }
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success, PHTVAXQueryGate.canQuery(pid: pid) else { return nil }
        return PHTVFocusedField(pid: pid, kind: kind(
            role: text(element, kAXRoleAttribute),
            subrole: text(element, kAXSubroleAttribute),
            namesPassword: { isLabelledPassword(element) }))
    }

    /// The labels stay as they are while the user types in the field.
    @MainActor private static var lastLabelled: (element: AXUIElement, isPassword: Bool)?

    @MainActor
    private static func isLabelledPassword(_ element: AXUIElement) -> Bool {
        if let lastLabelled, CFEqual(lastLabelled.element, element) { return lastLabelled.isPassword }
        let isPassword = [
            kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute, kAXIdentifierAttribute, "AXDOMIdentifier",
        ].contains { text(element, $0).map(namesPassword) ?? false }
        lastLabelled = (element, isPassword)
        return isPassword
    }

    /// Some fields for a password look like any other to Accessibility, so
    /// their labels count too.
    static func kind(role: String?, subrole: String?, namesPassword: () -> Bool) -> PHTVStandInSituation.Field {
        if subrole == kAXSecureTextFieldSubrole || role == kAXSecureTextFieldSubrole { return .password }
        guard let role, [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role) else { return .unknown }
        if namesPassword() { return .password }
        return role == kAXTextAreaRole ? .textArea : .textField
    }

    private static let passwordWords = ["password", "passwort", "passcode", "passphrase", "passwd", "mật khẩu", "mat khau", "matkhau"]

    static func namesPassword(_ label: String) -> Bool {
        let label = label.precomposedStringWithCanonicalMapping.lowercased()
        return passwordWords.contains { label.contains($0) }
    }

    private static func focusedElement(of element: AXUIElement) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private static func text(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as? String
    }
}
