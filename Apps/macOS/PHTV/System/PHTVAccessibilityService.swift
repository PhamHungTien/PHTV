//
//  PHTVAccessibilityService.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import AppKit
@preconcurrency import ApplicationServices
import Darwin

/// Decides whether the focused element is a Notion code block.
///
/// The Notion code-block fix swaps in a very different output strategy (AX
/// select + type-over instead of backspaces). Applying it anywhere else
/// corrupts typing, so a stale `true` must never survive a context change —
/// it leaked into Outlook and swallowed the diacritics of every word.
enum PHTVNotionCodeBlockPolicy {
    /// Age below which a cached answer may still stand in for a transient
    /// accessibility failure *inside* Notion.
    static let staleFallbackMs: UInt64 = 500

    /// - Parameters:
    ///   - inNotionContext: whether the focused app is Notion (or a browser on Notion).
    ///   - axDetected: accessibility verdict, or `nil` when it could not be read.
    ///   - cachedResult: previous answer.
    ///   - cacheAgeMs: age of `cachedResult`, or `nil` when there is no cache.
    static func resolve(
        inNotionContext: Bool,
        axDetected: Bool?,
        cachedResult: Bool,
        cacheAgeMs: UInt64?
    ) -> Bool {
        // Never carry a code-block verdict outside Notion.
        guard inNotionContext else { return false }

        if let axDetected {
            return axDetected
        }

        // Still inside Notion but accessibility failed to answer: keep the last
        // known verdict briefly rather than flip-flopping mid-word.
        if let cacheAgeMs, cacheAgeMs < staleFallbackMs {
            return cachedResult
        }

        return false
    }
}

/// Pure evidence classifier shared by the native and browser AX paths. Firefox
/// exposes DOM identifiers and attributed fonts differently from Chromium, so
/// relying on a generic substring search for "code" misses real code blocks and
/// can also match unrelated names such as "Visual Studio Code".
enum PHTVNotionCodeBlockEvidence {
    private static let notionHosts = ["notion.so", "notion.site", "notion.com"]
    private static let codeCompanionTokens: Set<String> = [
        "block", "editor", "language", "source", "copy", "snippet", "pre"
    ]
    private static let monospacedFontMarkers = [
        "mono", "menlo", "monaco", "courier", "consolas",
        "sourcecode", "firacode", "iawriter"
    ]

    static func isNotionWorkspaceURL(_ value: String?) -> Bool {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return false
        }

        // Firefox may expose AXDocument as a schemeless host/path while its
        // AXURL value is a full URL. Normalize both forms before validating the
        // host, and never accept a mere substring such as notion.so.evil.test.
        let candidate = value.contains("://") ? value : "https://\(value)"
        guard let host = URLComponents(string: candidate)?.host?.lowercased() else {
            return false
        }

        return notionHosts.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    static func attributeIndicatesCodeBlock(_ value: String?) -> Bool {
        guard let value, !value.isEmpty else { return false }
        let tokens = value
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }

        guard !tokens.isEmpty else { return false }
        if tokens.contains("codeblock") || tokens.contains("sourcecode") {
            return true
        }
        guard tokens.contains("code") else { return false }
        return tokens.count == 1 || tokens.contains(where: codeCompanionTokens.contains)
    }

    static func fontIndicatesCodeBlock(name: String?, family: String?) -> Bool {
        [name, family]
            .compactMap { $0?.lowercased().filter(\.isLetter) }
            .contains { normalized in
                monospacedFontMarkers.contains { normalized.contains($0) }
            }
    }
}

@objcMembers
final class PHTVAccessibilityService: NSObject {
    private struct AccessibilityCacheState {
        var lastTerminalPanelResult = false
        var lastTerminalPanelCheckTime: UInt64 = 0
        var lastClaudeCodeSessionResult = false
        var lastClaudeCodeSessionCheckTime: UInt64 = 0
        var lastAddressBarResult = false
        var lastAddressBarCheckTime: UInt64 = 0
        /// Keystrokes after a focus change that re-check instead of caching "not an address bar".
        var addressBarFreshFocusProbes = 0
        var lastNotionCodeBlockResult = false
        var lastNotionCodeBlockCheckTime: UInt64 = 0
        var lastNativeTextReplacementBundleId: String?
        var lastNativeTextReplacementResult = false
        var lastNativeTextReplacementCheckTime: UInt64 = 0
    }

    private final class AccessibilityCacheStateBox: @unchecked Sendable {
        private let lock = NSLock()
        private var state = AccessibilityCacheState()

        func withLock<T>(_ body: (inout AccessibilityCacheState) -> T) -> T {
            lock.lock()
            defer { lock.unlock() }
            return body(&state)
        }
    }

    private static let cacheState = AccessibilityCacheStateBox()

    private static let uppercaseAbbreviationSet: Set<String> = [
        "mr", "mrs", "ms", "dr", "prof", "sr", "jr", "st",
        "vs", "etc", "eg", "ie",
        "tp", "q", "p", "ths", "ts", "gs", "pgs"
    ]

    private class func isAsciiWhitespace(_ c: unichar) -> Bool {
        c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D
    }

    private class func isAsciiLetter(_ c: unichar) -> Bool {
        (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A)
    }

    private class func isAsciiDigit(_ c: unichar) -> Bool {
        c >= 0x30 && c <= 0x39
    }

    private class func isAsciiClosingPunct(_ c: unichar) -> Bool {
        c == 0x22 || c == 0x27 || c == 0x29 || c == 0x5D || c == 0x7D
    }

    private class func isAsciiSentenceTerminator(_ c: unichar) -> Bool {
        c == 0x2E || c == 0x21 || c == 0x3F
    }

    @objc(stringEqualCanonicalForAX:rhs:)
    class func stringEqualCanonicalForAX(_ lhs: String?, rhs: String?) -> Bool {
        if lhs == rhs {
            return true
        }
        guard let lhs, let rhs else {
            return false
        }
        if lhs == rhs {
            return true
        }
        if lhs.precomposedStringWithCanonicalMapping == rhs.precomposedStringWithCanonicalMapping {
            return true
        }
        return lhs.decomposedStringWithCanonicalMapping == rhs.decomposedStringWithCanonicalMapping
    }

    @objc(shouldPrimeUppercaseFromAXSkippingAccessibility:uppercaseEnabled:uppercaseExcluded:)
    class func shouldPrimeUppercaseFromAX(skipAccessibility: Bool,
                                          uppercaseEnabled: Bool,
                                          uppercaseExcluded: Bool) -> Bool {
        guard uppercaseEnabled, !uppercaseExcluded, !skipAccessibility else {
            return false
        }

        let systemWide = AXUIElementCreateSystemWide()
        guard let focusedElement = elementAttribute(systemWide, kAXFocusedUIElementAttribute) else {
            return false
        }

        var valueRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focusedElement, kAXValueAttribute as CFString, &valueRef) == .success else {
            return false
        }

        let valueString: String
        if let valueRef,
           CFGetTypeID(valueRef) == CFStringGetTypeID(),
           let casted = valueRef as? String {
            valueString = casted
        } else {
            valueString = ""
        }

        let valueNSString = valueString as NSString
        var caretLocation = valueNSString.length
        var rangeRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(focusedElement, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
           let rangeRef,
           CFGetTypeID(rangeRef) == AXValueGetTypeID() {
            var sel = CFRange()
            let axRange = unsafeDowncast(rangeRef, to: AXValue.self)
            if AXValueGetValue(axRange, .cfRange, &sel) {
                caretLocation = sel.location
            }
        }

        if caretLocation <= 0 {
            return true
        }
        if caretLocation > valueNSString.length {
            caretLocation = valueNSString.length
        }

        var idx = caretLocation - 1

        while idx >= 0 && isAsciiWhitespace(valueNSString.character(at: idx)) {
            idx -= 1
        }
        if idx < 0 {
            return true
        }

        var progressed = true
        while progressed {
            progressed = false
            while idx >= 0 && isAsciiClosingPunct(valueNSString.character(at: idx)) {
                idx -= 1
                progressed = true
            }
            while idx >= 0 && isAsciiWhitespace(valueNSString.character(at: idx)) {
                idx -= 1
                progressed = true
            }
        }
        if idx < 0 {
            return true
        }

        let lastChar = valueNSString.character(at: idx)
        if !isAsciiSentenceTerminator(lastChar) {
            return false
        }

        if lastChar != 0x2E {
            return true
        }

        var end = idx - 1
        while end >= 0 && isAsciiWhitespace(valueNSString.character(at: end)) {
            end -= 1
        }
        if end < 0 {
            return false
        }

        var start = end
        while start >= 0 {
            let c = valueNSString.character(at: start)
            if isAsciiLetter(c) || isAsciiDigit(c) {
                start -= 1
                continue
            }
            break
        }

        let tokenStart = start + 1
        let tokenLength = end - start
        if tokenLength <= 0 {
            return false
        }

        let token = valueNSString.substring(with: NSRange(location: tokenStart, length: tokenLength)).lowercased()

        var allDigits = true
        for char in token.utf16 {
            if !isAsciiDigit(char) {
                allDigits = false
                break
            }
        }
        if allDigits {
            return false
        }

        if token.count == 1 {
            return false
        }

        return !uppercaseAbbreviationSet.contains(token)
    }

    @objc(stringHasCanonicalPrefixForAX:prefix:)
    class func stringHasCanonicalPrefixForAX(_ value: String?, prefix: String?) -> Bool {
        guard let value, let prefix else {
            return false
        }
        if value.hasPrefix(prefix) {
            return true
        }
        if value.precomposedStringWithCanonicalMapping.hasPrefix(prefix.precomposedStringWithCanonicalMapping) {
            return true
        }
        return value.decomposedStringWithCanonicalMapping.hasPrefix(prefix.decomposedStringWithCanonicalMapping)
    }

    @objc(calculateDeleteStartForAX:caretLocation:backspaceCount:)
    class func calculateDeleteStartForAX(_ value: String?, caretLocation: Int, backspaceCount: Int) -> Int {
        guard let value else { return 0 }
        let valueNSString = value as NSString
        var start = max(0, min(caretLocation, valueNSString.length))
        var remaining = max(0, backspaceCount)
        // Engine backspaces count logical characters. Looking only at the last
        // N UTF-16 units can start on a combining mark ("a◌́" -> "aà") or split
        // a surrogate pair; normalization of that suffix cannot recover its
        // missing base. Walk complete composed sequences from the caret.
        while start > 0 && remaining > 0 {
            start = valueNSString.rangeOfComposedCharacterSequence(at: start - 1).location
            remaining -= 1
        }
        return start
    }

    @objc(replaceFocusedTextViaAX:insertText:)
    class func replaceFocusedTextViaAX(_ backspaceCount: Int, insertText: String?) -> Bool {
        replaceFocusedTextViaAX(backspaceCount, insertText: insertText, verify: false)
    }

    @objc(replaceFocusedTextViaAX:insertText:verify:)
    class func replaceFocusedTextViaAX(_ backspaceCount: Int, insertText: String?, verify: Bool) -> Bool {
        let textToInsert = insertText ?? ""
        guard let focusedElement = elementReceivingKeys() else { return false }

        // The letters typed a moment ago reach the field on their own way.
        // Editing before they are there would take away the wrong ones.
        var settledPlan: AXTextReplacementPlan?
        for attempt in 0..<4 {
            guard let plan = replacementPlan(
                in: focusedElement, backspaceCount: backspaceCount, insertion: textToInsert) else { return false }
            settledPlan = plan
            if backspaceCount == 0 || plan.looksSettled(insertion: textToInsert) { break }
            if attempt < 3 { usleep(3000) }
        }
        guard let plan = settledPlan else { return false }
        let newValue = plan.value
        let selectionAtEnd = plan.includesTrailingSelection

        // Write new value
        let writeError = AXUIElementSetAttributeValue(focusedElement, kAXValueAttribute as CFString, newValue as CFTypeRef)
        guard writeError == .success else {
            return false
        }

        // Set caret position
        var newSel = CFRange(location: plan.caret, length: 0)
        if let newRange = AXValueCreate(.cfRange, &newSel) {
            _ = AXUIElementSetAttributeValue(focusedElement, kAXSelectedTextRangeAttribute as CFString, newRange)
        }

        guard verify else {
            return true
        }

        // Verify value changed (some apps may apply AXValue asynchronously)
        for attempt in 0..<2 {
            var verifyValueRef: CFTypeRef?
            let verifyError = AXUIElementCopyAttributeValue(focusedElement, kAXValueAttribute as CFString, &verifyValueRef)
            let verifyStr: String
            if verifyError == .success,
               let verifyValueRef,
               CFGetTypeID(verifyValueRef) == CFStringGetTypeID(),
               let casted = verifyValueRef as? String {
                verifyStr = casted
            } else {
                verifyStr = ""
            }

            if verifyError == .success {
                if stringEqualCanonicalForAX(verifyStr, rhs: newValue) {
                    return true
                }
                if selectionAtEnd && stringHasCanonicalPrefixForAX(verifyStr, prefix: newValue) {
                    return true
                }
            }
            if attempt == 0 {
                usleep(2000)
            }
        }

        return false
    }

    /// The focused field of the app that gets the keys. A floating panel can
    /// have them while another app stays in front, and then the system-wide
    /// answer may name a field of that app.
    private class func elementReceivingKeys() -> AXUIElement? {
        let focused = elementAttribute(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute)
        let target = PHTVEventCallbackService.keyTargetPID
        guard let bundleId = PHTVEventRuntimeContextService.effectiveTargetBundleIdValue(),
              PHTVAXQueryGate.canQuery(pid: target) else { return focused }

        func belongsToTarget(_ pid: pid_t) -> Bool {
            pid == target || PHTVAppContextService.bundleId(fromPID: pid, skipAccessibility: true) == bundleId
        }
        var owner: pid_t = 0
        if let focused, AXUIElementGetPid(focused, &owner) == .success, belongsToTarget(owner) { return focused }
        guard PHTVAppContextService.bundleId(fromPID: target, skipAccessibility: true) == bundleId else { return focused }
        return elementAttribute(AXUIElementCreateApplication(target), kAXFocusedUIElementAttribute) ?? focused
    }

    private class func replacementPlan(
        in element: AXUIElement,
        backspaceCount: Int,
        insertion: String
    ) -> AXTextReplacementPlan? {
        var valueRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef) == .success,
              let valueRef, CFGetTypeID(valueRef) == CFStringGetTypeID(),
              let value = valueRef as? String else { return nil }

        // Never guess an end-of-field caret if the selected range is unavailable.
        // In that case let the existing keyboard fallback operate at the real caret.
        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeRef, CFGetTypeID(rangeRef) == AXValueGetTypeID() else { return nil }
        var selection = CFRange()
        guard AXValueGetValue(unsafeDowncast(rangeRef, to: AXValue.self), .cfRange, &selection) else { return nil }
        return AXTextReplacementPlan.make(
            value: value,
            selection: NSRange(location: selection.location, length: selection.length),
            backspaceCount: backspaceCount,
            insertion: insertion
        )
    }

    private class func stringAttribute(_ element: AXUIElement, _ attribute: String) -> String? {
        // Never query PHTV's own windows (see PHTVAXQueryGate).
        guard PHTVAXQueryGate.canQuery(element) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    private class func urlStringAttribute(_ element: AXUIElement, _ attribute: String) -> String? {
        // Never query PHTV's own windows (see PHTVAXQueryGate).
        guard PHTVAXQueryGate.canQuery(element) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value else {
            return nil
        }
        if let string = value as? String {
            return string
        }
        if let url = value as? URL {
            return url.absoluteString
        }
        return nil
    }

    private class func elementAttribute(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        // Never query PHTV's own windows (see PHTVAXQueryGate).
        guard PHTVAXQueryGate.canQuery(element) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let raw = value else {
            return nil
        }
        guard CFGetTypeID(raw) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeDowncast(raw, to: AXUIElement.self)
    }

    // MARK: - Electron accessibility bootstrap

    private final class ElectronAXBootstrapStateBox: @unchecked Sendable {
        private let lock = NSLock()
        private var enabledPids: Set<pid_t> = []

        /// Returns true when the pid was not enabled yet and the caller
        /// should perform the enable step now.
        func markIfNeeded(_ pid: pid_t) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            return enabledPids.insert(pid).inserted
        }

        func unmark(_ pid: pid_t) {
            lock.lock()
            defer { lock.unlock() }
            enabledPids.remove(pid)
        }
    }

    private static let electronAXBootstrapState = ElectronAXBootstrapStateBox()

    /// Chromium/Electron apps only build their DOM accessibility tree after an
    /// assistive client opts in via AXManualAccessibility. Without this the
    /// focused element of apps like Notion is invisible to PHTV, so
    /// per-context typing fixes (e.g. Notion code blocks) silently fail.
    /// Called on every frontmost-app change; enables once per app process.
    @objc class func ensureElectronAccessibility(forBundleId bundleId: String?) {
        guard PHTVAppDetectionService.isNotionApp(bundleId), let bundleId else { return }

        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleId) {
            let pid = app.processIdentifier
            guard pid > 0, electronAXBootstrapState.markIfNeeded(pid) else { continue }

            let appElement = AXUIElementCreateApplication(pid)
            let result = AXUIElementSetAttributeValue(
                appElement,
                "AXManualAccessibility" as CFString,
                kCFBooleanTrue
            )
            if result == .success {
                NSLog("[Accessibility] Enabled Electron accessibility tree for %@ (pid %d)",
                      bundleId, pid)
            } else {
                // The app may still be launching; retry on its next activation.
                electronAXBootstrapState.unmark(pid)
            }
        }
    }

    /// Selects the `count` UTF-16 units before the caret in the focused
    /// element so the next synthetic text event types over them. Returns true
    /// only when the selection was applied and verified by reading it back —
    /// Chromium/CodeMirror editors often accept AX selection changes but
    /// silently ignore AX text writes, which is exactly the combination this
    /// enables.
    @objc class func selectBackwardForTypeover(_ count: Int32) -> Bool {
        guard count > 0, let focused = focusedElement() else { return false }

        // Wait for the accessibility caret to settle: when typing fast, the
        // previous replacement text may still be committing in the renderer,
        // and selecting against a stale caret grabs the wrong characters
        // (dropped or duplicated letters). Two consecutive identical
        // zero-length reads mean the pending edits have landed.
        var caret = CFRange()
        var settled = false
        var lastLocation = -1
        for attempt in 0..<5 {
            var caretRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(
                    focused, kAXSelectedTextRangeAttribute as CFString, &caretRef) == .success,
                  let caretValue = caretRef else {
                return false
            }
            guard AXValueGetValue(caretValue as! AXValue, .cfRange, &caret) else {
                return false
            }
            if attempt > 0 && caret.length == 0 && caret.location == lastLocation {
                settled = true
                break
            }
            lastLocation = caret.length == 0 ? caret.location : -1
            usleep(8000)
        }
        guard settled, caret.location >= Int(count) else {
            return false
        }

        var selection = CFRange(location: caret.location - Int(count), length: Int(count))
        guard let selectionValue = AXValueCreate(.cfRange, &selection) else { return false }
        guard AXUIElementSetAttributeValue(
                focused, kAXSelectedTextRangeAttribute as CFString, selectionValue) == .success else {
            return false
        }

        // Chromium applies the selection asynchronously in the renderer, with
        // latency jitter while it is busy rendering keystrokes. Poll briefly
        // until the selection is confirmed before letting the replacement
        // text type over it.
        for _ in 0..<4 {
            usleep(12000)
            var verifyRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(
                    focused, kAXSelectedTextRangeAttribute as CFString, &verifyRef) == .success,
                  let verifyValue = verifyRef else {
                break
            }
            var applied = CFRange()
            guard AXValueGetValue(verifyValue as! AXValue, .cfRange, &applied) else { break }
            if applied.location == selection.location && applied.length == selection.length {
                return true
            }
        }

        // The selection could still apply late; restore the original caret so
        // the fallback deletion path cannot double-delete on top of it.
        var originalCaret = caret
        if let caretValue = AXValueCreate(.cfRange, &originalCaret) {
            AXUIElementSetAttributeValue(
                focused, kAXSelectedTextRangeAttribute as CFString, caretValue)
            usleep(8000)
        }
        return false
    }

    /// Timeout for AX reads made while a keystroke waits. Set on the
    /// system-wide element it applies to every element without its own.
    static let tapThreadTimeout: Float = 0.05

    private class func focusedElement(timeout: Float = tapThreadTimeout) -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        _ = AXUIElementSetMessagingTimeout(systemWide, timeout)
        let element = elementAttribute(systemWide, kAXFocusedUIElementAttribute)
        if timeout != tapThreadTimeout {
            // A longer one-off wait must not become the global timeout for
            // every later read on the tap thread.
            _ = AXUIElementSetMessagingTimeout(systemWide, tapThreadTimeout)
        }
        return element
    }

    private class func focusedApplicationElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        _ = AXUIElementSetMessagingTimeout(systemWide, tapThreadTimeout)
        return elementAttribute(systemWide, kAXFocusedApplicationAttribute)
    }

    private class func focusedWindowTitleForFrontmostApp() -> String? {
        guard let focusedWindow = focusedWindowForFrontmostApp() else {
            return nil
        }

        return stringAttribute(focusedWindow, kAXTitleAttribute)
    }

    private class func focusedWindowDocumentForFrontmostApp() -> String? {
        guard let focusedWindow = focusedWindowForFrontmostApp() else {
            return nil
        }

        return stringAttribute(focusedWindow, kAXDocumentAttribute)
    }

    /// Read-only context accessors used by input policies. They intentionally
    /// expose only URL/title metadata, never field contents or selected text.
    @objc(focusedWindowDocumentForFrontmostAppValue)
    class func focusedWindowDocumentForFrontmostAppValue() -> String? {
        focusedWindowDocumentForFrontmostApp()
    }

    @objc(focusedWindowTitleForFrontmostAppValue)
    class func focusedWindowTitleForFrontmostAppValue() -> String? {
        focusedWindowTitleForFrontmostApp()
    }

    /// Firefox usually exposes the active web page URL on AXWebArea rather
    /// than on AXWindow.AXDocument. Walk from the actual editor to that web
    /// area so a Notion page does not depend on the localized window title.
    private class func focusedHierarchyContainsNotionURL() -> Bool {
        guard var current = focusedElement() else { return false }

        for _ in 0..<14 {
            for attribute in [kAXURLAttribute, kAXDocumentAttribute] {
                if PHTVNotionCodeBlockEvidence.isNotionWorkspaceURL(
                    urlStringAttribute(current, attribute)
                ) {
                    return true
                }
            }
            guard let parent = elementAttribute(current, kAXParentAttribute) else {
                break
            }
            current = parent
        }
        return false
    }

    private class func focusedWindowForFrontmostApp() -> AXUIElement? {
        guard let appElement = focusedApplicationElement() else {
            return nil
        }
        return elementAttribute(appElement, kAXFocusedWindowAttribute)
    }

    private class func focusedAppBundleId() -> String? {
        PHTVAppContextService.currentFrontmostBundleId()
    }

    private class func isNotionWorkspaceContext() -> Bool {
        let bundleId = focusedAppBundleId()
        if PHTVAppDetectionService.isNotionApp(bundleId) {
            return true
        }

        guard PHTVAppDetectionService.isBrowserApp(bundleId) else {
            return false
        }

        if PHTVNotionCodeBlockEvidence.isNotionWorkspaceURL(
            focusedWindowDocumentForFrontmostApp()
        ) || focusedHierarchyContainsNotionURL() {
            return true
        }

        if let title = focusedWindowTitleForFrontmostApp()?.lowercased(),
           title.contains("notion") {
            return true
        }

        return false
    }

    @objc(isZaloContextForBundleId:)
    class func isZaloContext(forBundleId bundleId: String?) -> Bool {
        PHTVAppDetectionService.isZaloContext(
            bundleId: bundleId,
            document: focusedWindowDocumentForFrontmostApp(),
            windowTitle: focusedWindowTitleForFrontmostApp()
        )
    }

    @objc(isGoogleSheetsContextForBundleId:)
    class func isGoogleSheetsContext(forBundleId bundleId: String?) -> Bool {
        PHTVAppDetectionService.isGoogleSheetsContext(
            bundleId: bundleId,
            document: focusedWindowDocumentForFrontmostApp(),
            windowTitle: focusedWindowTitleForFrontmostApp()
        )
    }

    private class func containsAddressBarKeyword(_ value: String?, bundleId: String?) -> Bool {
        guard let value else {
            return false
        }
        var keywords = ["Address", "Omnibox", "Location", "URL", "Địa chỉ"]
        if PHTVAppDetectionService.isSafariApp(bundleId) {
            keywords.append("Smart Search")
        }
        for keyword in keywords {
            if value.range(of: keyword, options: .caseInsensitive) != nil {
                return true
            }
        }
        return false
    }

    class func addressBarClassification(
        role: String?,
        positiveKeywordMatch: Bool,
        foundWebArea: Bool,
        strictDetection: Bool
    ) -> Bool {
        if positiveKeywordMatch {
            return true
        }
        if foundWebArea {
            return false
        }

        switch role {
        case "AXComboBox":
            return true
        case "AXTextField", "AXSearchField":
            return !strictDetection
        default:
            // In strict mode (e.g. Cốc Cốc) only explicitly-identified roles are
            // treated as address bars. Unknown roles like AXRow/AXList that appear
            // in search-history dropdowns are rejected so the browser fix is not
            // incorrectly applied to suggestion fields.
            return !strictDetection
        }
    }

    private class func readAddressBarCache() -> (result: Bool, checkTime: UInt64) {
        cacheState.withLock { state in
            (state.lastAddressBarResult, state.lastAddressBarCheckTime)
        }
    }

    private class func writeAddressBarCache(result: Bool, checkTime: UInt64) {
        cacheState.withLock { state in
            state.lastAddressBarResult = result
            state.lastAddressBarCheckTime = checkTime
        }
    }

    @objc class func invalidateAddressBarCache() {
        cacheState.withLock { state in
            state.lastAddressBarResult = false
            state.lastAddressBarCheckTime = 0
            state.addressBarFreshFocusProbes = addressBarFreshFocusProbeLimit
        }
    }

    private static let addressBarFreshFocusProbeLimit = 3

    /// Right after a focus change the browser may still report the previous
    /// element. A negative answer is then not cached for the next few
    /// keystrokes, so the key that needs the omnibox fix sees the real field.
    private class func consumeAddressBarFreshFocusProbe() -> Bool {
        cacheState.withLock { state in
            guard state.addressBarFreshFocusProbes > 0 else { return false }
            state.addressBarFreshFocusProbes -= 1
            return true
        }
    }

    private class func readNotionCodeBlockCache() -> (result: Bool, checkTime: UInt64) {
        cacheState.withLock { state in
            (state.lastNotionCodeBlockResult, state.lastNotionCodeBlockCheckTime)
        }
    }

    private class func writeNotionCodeBlockCache(result: Bool, checkTime: UInt64) {
        cacheState.withLock { state in
            state.lastNotionCodeBlockResult = result
            state.lastNotionCodeBlockCheckTime = checkTime
        }
    }

    @objc class func invalidateNotionCodeBlockCache() {
        writeNotionCodeBlockCache(result: false, checkTime: 0)
    }

    private class func readNativeTextReplacementCache() -> (
        bundleId: String?,
        result: Bool,
        checkTime: UInt64
    ) {
        cacheState.withLock { state in
            (
                state.lastNativeTextReplacementBundleId,
                state.lastNativeTextReplacementResult,
                state.lastNativeTextReplacementCheckTime
            )
        }
    }

    private class func writeNativeTextReplacementCache(
        bundleId: String?,
        result: Bool,
        checkTime: UInt64
    ) {
        cacheState.withLock { state in
            state.lastNativeTextReplacementBundleId = bundleId
            state.lastNativeTextReplacementResult = result
            state.lastNativeTextReplacementCheckTime = checkTime
        }
    }

    /// Resolves the native Text Replacement handoff once per short AX cache
    /// window. This keeps the decision on the event-tap hot path cheap while
    /// still following browser URL/title changes quickly.
    @objc(nativeTextReplacementContextForBundleId:)
    class func nativeTextReplacementContext(forBundleId bundleId: String?) -> Bool {
        guard let bundleId, !bundleId.isEmpty else { return false }

        if !PHTVAppDetectionService.isBrowserApp(bundleId) {
            return PHTVSystemTextReplacementService.shouldDeferToNativeTextReplacement(
                forBundleId: bundleId
            )
        }

        let now = mach_absolute_time()
        let cache = readNativeTextReplacementCache()
        let elapsedMs = cache.checkTime > 0
            ? PHTVTimingService.elapsedMs(from: cache.checkTime, to: now)
            : UInt64.max
        if cache.bundleId == bundleId, elapsedMs < 150 {
            return cache.result
        }

        // Chromium's address bar does not apply the replacement, unlike its web
        // pages, so PHTV expands the shortcut there (issue #245).
        let result = PHTVSystemTextReplacementService.shouldDeferToNativeTextReplacement(
            forBundleId: bundleId,
            document: focusedWindowDocumentForFrontmostApp(),
            windowTitle: focusedWindowTitleForFrontmostApp()
        ) && !(PHTVAppDetectionService.addressBarSkipsNativeTextReplacement(bundleId) &&
               isFocusedElementNamedAddressBar(bundleId: bundleId))
        writeNativeTextReplacementCache(bundleId: bundleId, result: result, checkTime: now)
        return result
    }

    /// Strict address bar test for text replacement decisions. Unlike
    /// isFocusedElementAddressBar(), which guesses from the role when it cannot
    /// reach the page's web area (a deeply nested chat editor counts as an
    /// address bar there), this requires the field to name itself as one.
    private class func isFocusedElementNamedAddressBar(bundleId: String) -> Bool {
        guard let focused = focusedElement() else { return false }
        let labels = [kAXDescriptionAttribute, kAXTitleAttribute, "AXIdentifier"].map {
            stringAttribute(focused, $0)
        }
        guard labels.contains(where: { containsAddressBarKeyword($0, bundleId: bundleId) }) else {
            return false
        }
        // A web form field labelled "address" or "URL" sits inside the page.
        var current = focused
        for _ in 0..<40 {
            guard let parent = elementAttribute(current, kAXParentAttribute) else { break }
            if stringAttribute(parent, kAXRoleAttribute) == "AXWebArea" { return false }
            current = parent
        }
        return true
    }

    @objc class func invalidateNativeTextReplacementCache() {
        writeNativeTextReplacementCache(bundleId: nil, result: false, checkTime: 0)
    }

    @objc class func invalidateTerminalContextCaches() {
        cacheState.withLock { state in
            state.lastTerminalPanelResult = false
            state.lastTerminalPanelCheckTime = 0
            state.lastClaudeCodeSessionResult = false
            state.lastClaudeCodeSessionCheckTime = 0
        }
    }

    @objc class func invalidateContextDetectionCaches() {
        invalidateAddressBarCache()
        invalidateNotionCodeBlockCache()
        invalidateNativeTextReplacementCache()
        // Also reset terminal/Claude Code session caches so focus changes
        // are reflected on the next keypress (e.g., clicking into a new session).
        invalidateTerminalContextCaches()
    }

    @objc class func isFocusedElementAddressBar() -> Bool {
        let now = mach_absolute_time()
        let cache = readAddressBarCache()
        let elapsedMs = PHTVTimingService.elapsedMs(from: cache.checkTime, to: now)

        // Cache valid for 500ms
        if cache.checkTime > 0 && elapsedMs < 500 {
            return cache.result
        }

        var isAddressBar = false // Default to NO (Address Bar) for safety in web pages
        let bundleId = focusedAppBundleId()
        let strictDetection = PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
            .needsStrictAddressBarDetection

        // Right after a click or focus change (cache invalidated) a browser is
        // often still rebuilding its accessibility tree and misses the 50 ms
        // budget. Missing the omnibox there lets its inline autocomplete swallow
        // the replacement backspace ("dd" -> "dđ"), so the first key after a
        // focus change waits a little longer for the answer.
        let freshFocus = cache.checkTime == 0
        guard let focused = focusedElement() ?? (freshFocus ? focusedElement(timeout: 0.25) : nil) else {
            // AX failed: use recent cached result, otherwise safe default (false).
            if cache.checkTime > 0 && elapsedMs < 2000 {
                isAddressBar = cache.result
            } else {
                isAddressBar = false
            }
            writeAddressBarCache(result: isAddressBar, checkTime: now)
            return isAddressBar
        }

        let role = stringAttribute(focused, kAXRoleAttribute)

        // Strategy 1: positive keyword match
        let attributesToCheck: [String] = [
            kAXTitleAttribute,
            kAXDescriptionAttribute,
            kAXRoleDescriptionAttribute,
            "AXIdentifier"
        ]

        var positiveMatch = false
        for attr in attributesToCheck {
            if containsAddressBarKeyword(stringAttribute(focused, attr), bundleId: bundleId) {
                positiveMatch = true
                break
            }
        }

        // Strategy 2: negative identification via parent hierarchy
        var foundWebArea = (role == "AXWebArea")
        var current: AXUIElement? = focused

        // Walk up to 16 levels to find AXWebArea in deep web DOM hierarchies
        for _ in 0..<16 {
            guard !foundWebArea,
                  let currentElement = current,
                  let parent = elementAttribute(currentElement, kAXParentAttribute) else {
                break
            }

            if stringAttribute(parent, kAXRoleAttribute) == "AXWebArea" {
                foundWebArea = true
                break
            }
            current = parent
        }

        isAddressBar = addressBarClassification(
            role: role,
            positiveKeywordMatch: positiveMatch,
            foundWebArea: foundWebArea,
            strictDetection: strictDetection
        )

        if freshFocus, !isAddressBar, consumeAddressBarFreshFocusProbe() {
            return false
        }
        writeAddressBarCache(result: isAddressBar, checkTime: now)
        return isAddressBar
    }

    /// Only Notion itself, or a browser that could be showing Notion, can ever
    /// host a Notion code block. Resolved from the cached frontmost bundle id,
    /// so this costs nothing on the per-keystroke path.
    private class func isNotionCapableApp() -> Bool {
        let bundleId = focusedAppBundleId()
        return PHTVAppDetectionService.isNotionApp(bundleId)
            || PHTVAppDetectionService.isBrowserApp(bundleId)
    }

    private class func elementIndicatesNotionCodeBlock(_ element: AXUIElement) -> Bool {
        let attributes: [String] = [
            kAXRoleDescriptionAttribute,
            kAXDescriptionAttribute,
            kAXHelpAttribute,
            kAXTitleAttribute,
            "AXIdentifier",
            // Firefox exposes the backing DOM id through this attribute.
            "AXDOMIdentifier",
            kAXRoleAttribute,
            kAXSubroleAttribute,
            kAXPlaceholderValueAttribute
        ]

        return attributes.contains { attribute in
            PHTVNotionCodeBlockEvidence.attributeIndicatesCodeBlock(
                stringAttribute(element, attribute)
            )
        }
    }

    /// Browser accessibility trees do not always retain Notion's DOM class or
    /// id on the editable node. The attributed character at the caret is a
    /// reliable secondary signal because Notion renders code using a monospace
    /// font while normal page text uses its proportional UI font.
    private class func elementUsesMonospacedTextAtCaret(_ element: AXUIElement) -> Bool {
        var selectedRangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
                element,
                kAXSelectedTextRangeAttribute as CFString,
                &selectedRangeRef
              ) == .success,
              let selectedRangeValue = selectedRangeRef,
              CFGetTypeID(selectedRangeValue) == AXValueGetTypeID() else {
            return false
        }

        var selectedRange = CFRange()
        guard AXValueGetValue(selectedRangeValue as! AXValue, .cfRange, &selectedRange),
              selectedRange.location >= 0 else {
            return false
        }

        var valueRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
                element,
                kAXValueAttribute as CFString,
                &valueRef
              ) == .success,
              let value = valueRef as? String else {
            return false
        }

        let valueLength = (value as NSString).length
        guard valueLength > 0 else { return false }
        let characterLocation = selectedRange.location > 0
            ? min(selectedRange.location - 1, valueLength - 1)
            : 0
        var characterRange = CFRange(location: characterLocation, length: 1)
        guard let characterRangeValue = AXValueCreate(.cfRange, &characterRange) else {
            return false
        }

        var attributedStringRef: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
                element,
                kAXAttributedStringForRangeParameterizedAttribute as CFString,
                characterRangeValue,
                &attributedStringRef
              ) == .success,
              let attributedStringRef,
              CFGetTypeID(attributedStringRef) == CFAttributedStringGetTypeID() else {
            return false
        }

        let attributedString = unsafeDowncast(attributedStringRef, to: CFAttributedString.self)
        let fontTextAttribute = kAXFontTextAttribute.takeUnretainedValue()
        let fontNameKey = kAXFontNameKey.takeUnretainedValue() as String
        let fontFamilyKey = kAXFontFamilyKey.takeUnretainedValue() as String
        guard CFAttributedStringGetLength(attributedString) > 0,
              let fontValue = CFAttributedStringGetAttribute(
                attributedString,
                0,
                fontTextAttribute,
                nil
              ) as? NSDictionary else {
            return false
        }

        return PHTVNotionCodeBlockEvidence.fontIndicatesCodeBlock(
            name: fontValue[fontNameKey] as? String,
            family: fontValue[fontFamilyKey] as? String
        )
    }

    @objc class func isNotionCodeBlock() -> Bool {
        let now = mach_absolute_time()

        // Outside a Notion-capable app the answer is always false, and any
        // cached `true` is dropped immediately. Reusing it across apps applied
        // Notion's code-block output strategy (AX select + type-over) inside
        // unrelated editors such as Outlook, which swallowed the replacement
        // text and left words without their diacritics.
        guard isNotionCapableApp() else {
            writeNotionCodeBlockCache(result: false, checkTime: now)
            return false
        }

        let cache = readNotionCodeBlockCache()
        let elapsedMs = PHTVTimingService.elapsedMs(from: cache.checkTime, to: now)

        // Cache valid for 120ms to reduce AX pressure in hot typing path.
        if cache.checkTime > 0 && elapsedMs < 120 {
            return cache.result
        }

        let inNotionContext = isNotionWorkspaceContext()
        var axDetected: Bool?

        if inNotionContext, let focused = focusedElement() {
            let isBrowser = PHTVAppDetectionService.isBrowserApp(focusedAppBundleId())

            // In Firefox the font is normally the only code-specific evidence
            // retained on the focused editable node. Check it first to avoid a
            // large ancestor/attribute walk on every transformed syllable.
            var detected = isBrowser && elementUsesMonospacedTextAtCaret(focused)
            var current: AXUIElement? = focused
            var depth = 0
            while let element = current, depth < 14, !detected {
                detected = elementIndicatesNotionCodeBlock(element)
                current = elementAttribute(element, kAXParentAttribute)
                depth += 1
            }
            axDetected = detected
        }

        let isCodeBlock = PHTVNotionCodeBlockPolicy.resolve(
            inNotionContext: inNotionContext,
            axDetected: axDetected,
            cachedResult: cache.result,
            cacheAgeMs: cache.checkTime > 0 ? elapsedMs : nil
        )

        writeNotionCodeBlockCache(result: isCodeBlock, checkTime: now)
        return isCodeBlock
    }

    @objc class func isTerminalPanelFocused() -> Bool {
        let now = mach_absolute_time()
        let cached = cacheState.withLock { state in
            (state.lastTerminalPanelResult, state.lastTerminalPanelCheckTime)
        }
        if cached.1 != 0,
           PHTVTimingService.elapsedMs(from: cached.1, to: now) < 100 {
            return cached.0
        }

        var isTerminalPanel = false
        if let focused = focusedElement() {
            let attributes: [String] = [
                kAXDescriptionAttribute,
                kAXRoleDescriptionAttribute,
                kAXHelpAttribute,
                kAXTitleAttribute,
                "AXIdentifier",
                kAXRoleAttribute,
                kAXSubroleAttribute
            ]

            let bundleId = focusedAppBundleId()
            let isIDE = PHTVAppDetectionService.isIDEApp(bundleId)
            let windowTitle = isIDE ? focusedWindowTitleForFrontmostApp() : nil

            var current: AXUIElement? = focused
            for _ in 0..<8 {
                guard let currentElement = current else {
                    break
                }
                for attr in attributes {
                    if let value = stringAttribute(currentElement, attr) {
                        if PHTVAppDetectionService.containsTerminalKeyword(value) {
                            isTerminalPanel = true
                            break
                        }
                        if isIDE && !isTerminalPanel &&
                            (value == "AXTextArea" || value == "AXGroup" || value == "AXScrollArea") &&
                            PHTVAppDetectionService.containsTerminalKeyword(windowTitle) {
                            isTerminalPanel = true
                            break
                        }
                    }
                }
                if isTerminalPanel {
                    break
                }
                current = elementAttribute(currentElement, kAXParentAttribute)
                if current == nil {
                    break
                }
            }

            if !isTerminalPanel,
               isIDE,
               PHTVAppDetectionService.containsTerminalKeyword(windowTitle) {
                isTerminalPanel = true
            }
        }

        cacheState.withLock { state in
            state.lastTerminalPanelResult = isTerminalPanel
            state.lastTerminalPanelCheckTime = now
        }
        return isTerminalPanel
    }

    @objc class func isClaudeCodeSessionFocused() -> Bool {
        let now = mach_absolute_time()
        let cached = cacheState.withLock { state in
            (state.lastClaudeCodeSessionResult, state.lastClaudeCodeSessionCheckTime)
        }
        // 200ms cache reduces AX tree traversal frequency during active typing.
        // Claude Code sessions rarely change mid-typing; stale results are acceptable.
        if cached.1 != 0,
           PHTVTimingService.elapsedMs(from: cached.1, to: now) < 200 {
            return cached.0
        }

        let bundleId = focusedAppBundleId()
        let isTerminalApp = PHTVAppDetectionService.isTerminalApp(bundleId)
        let isIDEApp = PHTVAppDetectionService.isIDEApp(bundleId)
        let isCliContainer = isTerminalApp || isIDEApp
        var isClaudeCodeSession = false

        if isCliContainer {
            let shouldInspect = isTerminalApp || (isIDEApp && isTerminalPanelFocused())
            if shouldInspect &&
                PHTVAppDetectionService.containsClaudeCodeKeyword(focusedWindowTitleForFrontmostApp()) {
                isClaudeCodeSession = true
            } else if shouldInspect, let focused = focusedElement() {
                let attributes: [String] = [
                    kAXDescriptionAttribute,
                    kAXRoleDescriptionAttribute,
                    kAXHelpAttribute,
                    kAXTitleAttribute,
                    "AXIdentifier",
                    kAXRoleAttribute,
                    kAXSubroleAttribute
                ]

                var current: AXUIElement? = focused
                for _ in 0..<8 {
                    guard let currentElement = current else {
                        break
                    }

                    for attr in attributes {
                        if PHTVAppDetectionService.containsClaudeCodeKeyword(
                            stringAttribute(currentElement, attr)
                        ) {
                            isClaudeCodeSession = true
                            break
                        }
                    }

                    if isClaudeCodeSession {
                        break
                    }

                    current = elementAttribute(currentElement, kAXParentAttribute)
                }
            }
        }

        cacheState.withLock { state in
            state.lastClaudeCodeSessionResult = isClaudeCodeSession
            state.lastClaudeCodeSessionCheckTime = now
        }
        return isClaudeCodeSession
    }

    @discardableResult
    @objc class func requestAccessibilityPrompt() -> Bool {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [promptKey: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    @objc class func openAccessibilityPreferences() {
        _ = requestAccessibilityPrompt()
        openSystemSettings(urlStrings: accessibilitySettingsURLs)
    }

    @objc class func repairAndOpenAccessibilityPreferences() {
        if PHTVTCCMaintenanceService.resetAccessibilityEntry() {
            PHTVTCCMaintenanceService.restartTCCDaemon()
        }
        _ = requestAccessibilityPrompt()
        openSystemSettings(urlStrings: accessibilitySettingsURLs)
    }

    private static let accessibilitySettingsURLs = [
        "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
        "x-apple.systempreferences:com.apple.preference.security",
        "x-apple.systempreferences:com.apple.preference.universalaccess"
    ]

    private class func openSystemSettings(urlStrings: [String]) {
        for urlString in urlStrings {
            guard let url = URL(string: urlString) else { continue }
            if NSWorkspace.shared.open(url) {
                return
            }
        }

        let systemSettingsURL = URL(fileURLWithPath: "/System/Applications/System Settings.app")
        if FileManager.default.fileExists(atPath: systemSettingsURL.path) {
            NSWorkspace.shared.open(systemSettingsURL)
        }
    }
}
