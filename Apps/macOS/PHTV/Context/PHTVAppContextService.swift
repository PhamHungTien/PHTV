//
//  PHTVAppContextService.swift
//  PHTV
//
//  Which app gets the keys.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation
import os

/// Where the keys go: an app, and in it maybe a search field or a terminal.
struct PHTVKeyTarget {
    /// The app that the key event names.
    let eventBundleId: String?
    /// The app that the focused element belongs to.
    let focusedBundleId: String?
    let spotlightActive: Bool
    /// The app that gets the keys.
    let app: PHTVCompatibilityProfile
    let isBrowser: Bool

    var bundleId: String? { app.bundleId }
}

enum PHTVAppContextService {
    // MARK: - The app in front

    private struct Frontmost {
        var bundleId: String?
        var readAt: UInt64 = 0
    }

    private static let frontmost = OSAllocatedUnfairLock(initialState: Frontmost())
    private static let frontmostCacheMs: UInt64 = 1000

    static func currentFrontmostBundleId() -> String? {
        let now = mach_absolute_time()
        let known = frontmost.withLock { $0 }
        if known.readAt > 0, PHTVTimingService.elapsedMs(from: known.readAt, to: now) < frontmostCacheMs { return known.bundleId }
        let bundleId = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        frontmost.withLock { $0 = Frontmost(bundleId: bundleId, readAt: now) }
        return bundleId
    }

    static func invalidateFrontmostBundleCache() { frontmost.withLock { $0 = Frontmost() } }

    static func updateFrontmostBundleCache(_ bundleId: String?) {
        frontmost.withLock { $0 = Frontmost(bundleId: bundleId, readAt: mach_absolute_time()) }
    }

    // MARK: - The app that gets the keys

    static func bundleId(fromPID pid: Int32, skipAccessibility: Bool) -> String? {
        PHTVCacheStateService.bundleIdFromPID(pid, skipAccessibility: skipAccessibility)
    }

    static func focusedBundleId(skippingAccessibility skipAccessibility: Bool, cacheDurationMs: UInt64) -> String? {
        guard !skipAccessibility else { return currentFrontmostBundleId() }
        let checkedAt = PHTVCacheStateService.lastSpotlightCheckTime()
        if checkedAt > 0, PHTVTimingService.elapsedMs(from: checkedAt, to: mach_absolute_time()) < cacheDurationMs,
           let bundleId = PHTVCacheStateService.cachedFocusedBundleId() { return bundleId }
        _ = PHTVSpotlightDetectionService.isSpotlightActive()
        return PHTVCacheStateService.cachedFocusedBundleId() ?? currentFrontmostBundleId()
    }

    /// The app the keys go to. Usually the app the key event names. A
    /// Spotlight-style search field is found through Accessibility, and so is
    /// an overlay panel such as Slidepad: when its page holds the focus, it is
    /// the target even if the event names the app underneath.
    static func effectiveBundleId(eventTarget: String?, focused: String?, spotlightActive: Bool) -> String? {
        if spotlightActive, let focused {
            return focused
        }
        if let focused, focused != eventTarget, PHTVAppDetectionService.isOverlayPanelApp(focused) {
            return focused
        }
        return eventTarget ?? focused
    }

    /// Finds out where the keys go. This asks Accessibility, so only when the
    /// answer matters: for a key that changes the text before it.
    static func keyTarget(eventBundleId: String?, skipAccessibility: Bool) -> PHTVKeyTarget {
        let spotlightActive = !skipAccessibility && PHTVSpotlightDetectionService.isSpotlightActive()
        let focusedBundleId = skipAccessibility
            ? currentFrontmostBundleId()
            : PHTVCacheStateService.cachedFocusedBundleId() ?? currentFrontmostBundleId()
        let bundleId = effectiveBundleId(eventTarget: eventBundleId, focused: focusedBundleId, spotlightActive: spotlightActive)
        let known = PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
        let isTerminalPanel = !skipAccessibility && known.isIDEApp && PHTVFocusedPlace.isTerminalPanel()
        let isClaudeCodeSession = !skipAccessibility && (known.isTerminalApp || isTerminalPanel)
            && PHTVFocusedPlace.isClaudeCodeSession()
        let app = PHTVCompatibilityProfileResolver.resolve(
            forBundleId: bundleId, spotlightActive: spotlightActive,
            isTerminalPanel: isTerminalPanel, isClaudeCodeSession: isClaudeCodeSession)
        return PHTVKeyTarget(
            eventBundleId: eventBundleId, focusedBundleId: focusedBundleId, spotlightActive: spotlightActive, app: app,
            isBrowser: app.isBrowser || PHTVCompatibilityProfileResolver.resolve(forBundleId: eventBundleId).isBrowser)
    }
}
