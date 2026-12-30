//
//  PHTVSpotlightDetectionService.swift
//  PHTV
//
//  Finds Spotlight and the search fields that work like it.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import ApplicationServices
import Carbon
import os

/// These fields drop the keys that a program sends, so their text is changed
/// through Accessibility.
enum PHTVSpotlightDetectionService {
    private static let cacheMs: UInt64 = 150
    /// Right after a change of focus every key asks again.
    private static let recheckMs: UInt64 = 100
    private static let sameChangeMs: UInt64 = 30
    private static let spotlight = "com.apple.Spotlight"

    static func isSpotlightActive() -> Bool {
        let now = mach_absolute_time()
        let checkedAt = PHTVCacheStateService.lastSpotlightCheckTime()
        let invalidatedAt = PHTVCacheStateService.lastSpotlightInvalidationTime()
        let isSettled = invalidatedAt == 0 || PHTVTimingService.elapsedMs(from: invalidatedAt, to: now) >= recheckMs
        if isSettled, checkedAt > 0, PHTVTimingService.elapsedMs(from: checkedAt, to: now) < cacheMs {
            return PHTVCacheStateService.cachedSpotlightActive()
        }

        guard let focused = PHTVAX.focusedElement() else {
            PHTVCacheStateService.updateSpotlightCache(false, pid: 0, bundleId: nil)
            return false
        }
        let pid = PHTVAX.pid(of: focused)
        guard pid != 0 else {
            PHTVCacheStateService.updateSpotlightCache(false, pid: 0, bundleId: nil)
            return false
        }
        let bundleId = PHTVCacheStateService.bundleIdFromPID(pid, skipAccessibility: false)
        let isSpotlight = bundleId != Bundle.main.bundleIdentifier
            && (bundleId?.hasPrefix(spotlight) == true || isSearchField(focused, bundleId: bundleId))
        PHTVCacheStateService.updateSpotlightCache(isSpotlight, pid: pid, bundleId: bundleId)
        return isSpotlight
    }

    private static func isSearchField(_ element: AXUIElement, bundleId: String?) -> Bool {
        // The address bar of a browser has a treatment of its own.
        if PHTVAppDetectionService.isBrowserApp(bundleId) { return false }
        let labels = [kAXSubroleAttribute, kAXIdentifierAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute]
        let field = PHTVAX.read(element, labels + [kAXRoleAttribute])
        switch field[kAXRoleAttribute] {
        case "AXSearchField": return true
        case kAXTextFieldRole, kAXTextAreaRole: return labels.contains { namesSearch(field[$0]) }
        default: return false
        }
    }

    static func namesSearch(_ label: String?) -> Bool {
        guard let label = label?.lowercased() else { return false }
        return ["search", "tìm", "filter", "lọc"].contains { label.contains($0) }
    }

    // MARK: - When the answer may have changed

    private static let lastFlags = OSAllocatedUnfairLock(initialState: CGEventFlags())

    static func handleSpotlightCacheInvalidation(_ type: CGEventType, keycode: CGKeyCode, flags: CGEventFlags) {
        let mayHaveChanged: Bool
        switch type {
        case .keyDown where keycode == kVK_Space && flags.contains(.maskCommand):
            mayHaveChanged = true
        case .keyDown where keycode == kVK_Escape, .leftMouseDown, .rightMouseDown:
            mayHaveChanged = PHTVCacheStateService.cachedSpotlightActive()
        case .flagsChanged:
            // Command goes down before a shortcut that opens a search field.
            mayHaveChanged = lastFlags.withLock { last in
                defer { last = flags }
                return last.contains(.maskCommand) != flags.contains(.maskCommand)
            }
        default:
            mayHaveChanged = false
        }
        if mayHaveChanged { PHTVCacheStateService.invalidateSpotlightCache(dedupWindowMs: sameChangeMs) }
    }
}
