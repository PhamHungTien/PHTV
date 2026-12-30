//
//  PHTVSpotlightDetectionService.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import Darwin
import AppKit
import ApplicationServices
import Carbon

@objcMembers
final class PHTVSpotlightDetectionService: NSObject {
    private static let spotlightForceRecheckAfterInvalidationMs: UInt64 = 100
    private static let spotlightCacheDurationMs: UInt64 = 150
    private static let spotlightInvalidationDedupMs: UInt64 = 30
    private static let spotlightBundleId = "com.apple.Spotlight"

    private static let searchKeywords: [String] = [
        "search",
        "tìm kiếm",
        "tìm",
        "filter",
        "lọc"
    ]

    private struct SpotlightRuntimeState {
        var lastRuntimeDebugLogTime: UInt64 = 0
        var lastEventFlags: CGEventFlags = []
    }

    private final class SpotlightRuntimeStateBox: @unchecked Sendable {
        private let lock = NSLock()
        private var state = SpotlightRuntimeState()

        func withLock<T>(_ body: (inout SpotlightRuntimeState) -> T) -> T {
            lock.lock()
            defer { lock.unlock() }
            return body(&state)
        }
    }

    private static let runtimeState = SpotlightRuntimeStateBox()

    private class func spotlightDebugEnabled() -> Bool {
#if DEBUG
        if let env = ProcessInfo.processInfo.environment["PHTV_SPOTLIGHT_DEBUG"], !env.isEmpty {
            return env != "0"
        }
        if let stored = UserDefaults.standard.object(forKey: "PHTV_SPOTLIGHT_DEBUG") as? NSNumber {
            return stored.intValue != 0
        }
#endif
        return false
    }

    private class func spotlightDebugLog(_ message: @autoclosure () -> String) {
        guard spotlightDebugEnabled() else {
            return
        }
        NSLog("[Spotlight] %@", message())
    }

    @objc(emitRuntimeDebugLog:throttleMs:)
    class func emitRuntimeDebugLog(_ message: String, throttleMs: UInt64) {
        guard spotlightDebugEnabled() else {
            return
        }

        let now = mach_absolute_time()
        let shouldLog = runtimeState.withLock { state -> Bool in
            if throttleMs > 0, state.lastRuntimeDebugLogTime > 0 {
                let elapsedMs = PHTVTimingService.elapsedMs(from: state.lastRuntimeDebugLogTime, to: now)
                if elapsedMs < throttleMs {
                    return false
                }
            }
            state.lastRuntimeDebugLogTime = now
            return true
        }
        guard shouldLog else {
            return
        }
        NSLog("[PHTV Spotlight] %@", message)
    }

    @objc class func containsSearchKeyword(_ value: String?) -> Bool {
        guard let lower = value?.lowercased(), !lower.isEmpty else {
            return false
        }
        for keyword in searchKeywords where lower.contains(keyword) {
            return true
        }
        return false
    }

    private class func stringAttribute(_ element: AXUIElement, _ attribute: String) -> String? {
        // Never query PHTV's own windows (see PHTVAXQueryGate).
        guard PHTVAXQueryGate.canQuery(element) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value,
              CFGetTypeID(value) == CFStringGetTypeID() else {
            return nil
        }
        return value as? String
    }

    private class func elementAttribute(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        // Never query PHTV's own windows (see PHTVAXQueryGate).
        guard PHTVAXQueryGate.canQuery(element) else { return nil }
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success,
              let value,
              CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private class func focusedElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        // This runs on the keyboard tap thread. Without a timeout a busy app
        // holds the keystroke for AX's default 6 s and macOS disables the tap.
        _ = AXUIElementSetMessagingTimeout(systemWide, PHTVAccessibilityService.tapThreadTimeout)
        return elementAttribute(systemWide, kAXFocusedUIElementAttribute)
    }

    private class func attributeContainsSearchKeyword(_ element: AXUIElement, _ attribute: String) -> Bool {
        containsSearchKeyword(stringAttribute(element, attribute))
    }

    @objc(isElementSpotlight:bundleId:)
    class func isElementSpotlight(_ element: AXUIElement?, bundleId: String?) -> Bool {
        guard let element else {
            return false
        }

        // Filter out browser address bars.
        if let bundleId, PHTVAppDetectionService.isBrowserApp(bundleId) {
            return false
        }

        guard let role = stringAttribute(element, kAXRoleAttribute) else {
            return false
        }

        if role == "AXSearchField" {
            return true
        }

        if role == "AXTextField" || role == "AXTextArea" {
            return attributeContainsSearchKeyword(element, kAXSubroleAttribute) ||
                attributeContainsSearchKeyword(element, kAXIdentifierAttribute) ||
                attributeContainsSearchKeyword(element, kAXDescriptionAttribute) ||
                attributeContainsSearchKeyword(element, kAXPlaceholderValueAttribute)
        }

        return false
    }

    @objc class func isSpotlightActive() -> Bool {
        let now = mach_absolute_time()

        var cachedResult = PHTVCacheStateService.cachedSpotlightActive()
        var lastCheck = PHTVCacheStateService.lastSpotlightCheckTime()
        let lastInvalidation = PHTVCacheStateService.lastSpotlightInvalidationTime()

        var elapsedMs = PHTVTimingService.elapsedMs(from: lastCheck, to: now)
        let elapsedSinceInvalidationMs = lastInvalidation > 0
            ? PHTVTimingService.elapsedMs(from: lastInvalidation, to: now)
            : UInt64.max

        // Skip cache immediately after invalidation to avoid stale transitions.
        if elapsedSinceInvalidationMs < spotlightForceRecheckAfterInvalidationMs {
            lastCheck = 0
            elapsedMs = UInt64.max
        }

        // Prevent stale YES if previous cache came from browser address bar.
        if lastCheck > 0 && cachedResult {
            let cachedBundleId = PHTVCacheStateService.cachedFocusedBundleId()
            if cachedBundleId != nil && PHTVAppDetectionService.isBrowserApp(cachedBundleId) {
                _ = PHTVCacheStateService.invalidateSpotlightCache(dedupWindowMs: spotlightInvalidationDedupMs)
                lastCheck = 0
                elapsedMs = UInt64.max
                cachedResult = false
            }
        }

        if elapsedMs < spotlightCacheDurationMs && lastCheck > 0 {
            return cachedResult
        }

        guard let focusedElement = focusedElement() else {
            PHTVCacheStateService.updateSpotlightCache(false, pid: 0, bundleId: nil)
            return false
        }

        var focusedPID: pid_t = 0
        guard AXUIElementGetPid(focusedElement, &focusedPID) == .success, focusedPID != 0 else {
            PHTVCacheStateService.updateSpotlightCache(false, pid: 0, bundleId: nil)
            return false
        }

        let bundleId = PHTVCacheStateService.bundleIdFromPID(Int32(focusedPID), skipAccessibility: false)

        if let bundleId, bundleId == Bundle.main.bundleIdentifier {
            PHTVCacheStateService.updateSpotlightCache(false, pid: Int32(focusedPID), bundleId: bundleId)
            return false
        }

        let elementLooksLikeSearchField = isElementSpotlight(focusedElement, bundleId: bundleId)
        if elementLooksLikeSearchField {
            if !cachedResult {
                spotlightDebugLog("✅ DETECTED: bundleId=\(bundleId ?? "(nil)"), pid=\(Int32(focusedPID))")
            }
            PHTVCacheStateService.updateSpotlightCache(true, pid: Int32(focusedPID), bundleId: bundleId)
            return true
        }

        if let bundleId,
           bundleId == spotlightBundleId || bundleId.hasPrefix(spotlightBundleId) {
            if !cachedResult {
                spotlightDebugLog("✅ DETECTED (by bundleId): bundleId=\(bundleId), pid=\(Int32(focusedPID))")
            }
            PHTVCacheStateService.updateSpotlightCache(true, pid: Int32(focusedPID), bundleId: bundleId)
            return true
        }

        if bundleId == nil {
            // Equivalent to PROC_PIDPATHINFO_MAXSIZE (4 * MAXPATHLEN) in libproc.
            let procPidPathBufferSize = 4096
            var pathBuffer = [CChar](repeating: 0, count: procPidPathBufferSize)
            if proc_pidpath(focusedPID, &pathBuffer, UInt32(pathBuffer.count)) > 0 {
                let path = pathBuffer.withUnsafeBufferPointer { buffer in
                    let end = buffer.firstIndex(of: 0) ?? buffer.count
                    let utf8Bytes = buffer.prefix(end).map { UInt8(bitPattern: $0) }
                    return String(decoding: utf8Bytes, as: UTF8.self)
                }
                if path.contains("Spotlight") {
                    if !cachedResult {
                        spotlightDebugLog("✅ DETECTED (by path): path=\(path), pid=\(Int32(focusedPID))")
                    }
                    PHTVCacheStateService.updateSpotlightCache(true, pid: Int32(focusedPID), bundleId: spotlightBundleId)
                    return true
                }
            }
        }

        if cachedResult {
            spotlightDebugLog("❌ LOST: now focused on bundleId=\(bundleId ?? "(nil)"), pid=\(Int32(focusedPID))")
        }
        PHTVCacheStateService.updateSpotlightCache(false, pid: Int32(focusedPID), bundleId: bundleId)
        return false
    }

    @objc class func isSafariAddressBar() -> Bool {
        // If cannot detect, assume address bar to preserve existing fallback behavior.
        guard let focused = focusedElement() else {
            return true
        }

        if let role = stringAttribute(focused, kAXRoleAttribute),
           role == "AXTextField" || role == "AXComboBox" || role == "AXSearchField" {
            return true
        }

        var current: AXUIElement? = focused
        for _ in 0..<10 {
            guard let currentElement = current else {
                break
            }
            if stringAttribute(currentElement, kAXRoleAttribute) == "AXWebArea" {
                return false
            }
            current = elementAttribute(currentElement, kAXParentAttribute)
            if current == nil {
                break
            }
        }

        // Not in web content => address bar/search field context.
        return true
    }

    @objc class func isSafariGoogleDocsOrSheets() -> Bool {
        guard let focused = focusedElement() else {
            return false
        }

        var pid: pid_t = 0
        guard AXUIElementGetPid(focused, &pid) == .success, pid != 0 else {
            return false
        }

        let appElement = AXUIElementCreateApplication(pid)
        guard let focusedWindow = elementAttribute(appElement, kAXFocusedWindowAttribute) else {
            return false
        }

        if let url = stringAttribute(focusedWindow, kAXDocumentAttribute),
           (url.contains("docs.google.com/document") ||
            url.contains("docs.google.com/spreadsheets") ||
            url.contains("docs.google.com/presentation") ||
            url.contains("docs.google.com/forms")) {
            return true
        }

        if let title = stringAttribute(focusedWindow, kAXTitleAttribute),
           (title.contains(" - Google Docs") ||
            title.contains(" - Google Sheets") ||
            title.contains(" - Google Slides") ||
            title.contains(" - Google Tài liệu") ||
            title.contains(" - Google Trang tính") ||
            title.contains(" - Google Biểu mẫu")) {
            return true
        }

        return false
    }

    @objc(handleSpotlightCacheInvalidation:keycode:flags:)
    class func handleSpotlightCacheInvalidation(_ type: CGEventType, keycode: CGKeyCode, flags: CGEventFlags) {
        let isCmdSpace = (type == .keyDown &&
                          keycode == CGKeyCode(kVK_Space) &&
                          flags.contains(.maskCommand))
        if isCmdSpace {
            invalidateSpotlightCache()
            return
        }

        if type == .keyDown && keycode == CGKeyCode(kVK_Escape) {
            if PHTVCacheStateService.cachedSpotlightActive() {
                invalidateSpotlightCache()
            }
            return
        }

        if type == .leftMouseDown || type == .rightMouseDown {
            if PHTVCacheStateService.cachedSpotlightActive() {
                invalidateSpotlightCache()
            }
        }

        let flagChangeMask = CGEventFlags.maskCommand.rawValue
        let shouldInvalidateFlagChange = runtimeState.withLock { state -> Bool in
            let changed = ((flags.rawValue ^ state.lastEventFlags.rawValue) & flagChangeMask) != 0
            state.lastEventFlags = flags
            return type == .flagsChanged && changed
        }
        if shouldInvalidateFlagChange {
            invalidateSpotlightCache()
        }
    }

    private class func invalidateSpotlightCache() {
        let status = PHTVCacheStateService.invalidateSpotlightCache(dedupWindowMs: spotlightInvalidationDedupMs)
        if status == 2 {
            spotlightDebugLog("🔄 CACHE INVALIDATED (was active)")
        }
    }
}
