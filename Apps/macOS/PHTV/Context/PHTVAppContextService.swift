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

/// Where the keys go: an app, and the place in it.
struct PHTVKeyTarget {
    /// The app that the key event names.
    let eventBundleId: String?
    let place: PHTVPlace
    /// The app that gets the keys.
    let app: PHTVCompatibilityProfile
    let isBrowser: Bool

    var bundleId: String? { app.bundleId }

    /// Whether what is typed here gets the Text Replacements of macOS from the
    /// app itself.
    var appliesTextReplacements: Bool {
        PHTVAppDetectionService.isBrowserApp(bundleId) ? place.appliesTextReplacements : app.supportsNativeSystemTextReplacements
    }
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

    /// Where the keys go. Mostly known already; otherwise this waits for
    /// Accessibility, so ask only when the answer matters.
    static func keyTarget(eventBundleId: String?, skipAccessibility: Bool) -> PHTVKeyTarget {
        let place = skipAccessibility ? PHTVPlace(bundleId: currentFrontmostBundleId()) : PHTVFocusedPlace.current(in: eventBundleId)
        let bundleId = effectiveBundleId(
            eventTarget: eventBundleId, focused: place.bundleId ?? currentFrontmostBundleId(), spotlightActive: place.isSearchField)
        let app = PHTVCompatibilityProfileResolver.resolve(
            forBundleId: bundleId, spotlightActive: place.isSearchField,
            isTerminalPanel: place.isTerminalPanel, isClaudeCodeSession: place.isClaudeCodeSession)
        return PHTVKeyTarget(
            eventBundleId: eventBundleId, place: place, app: app,
            isBrowser: app.isBrowser || PHTVCompatibilityProfileResolver.resolve(forBundleId: eventBundleId).isBrowser)
    }
}
