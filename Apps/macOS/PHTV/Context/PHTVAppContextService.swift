//
//  PHTVAppContextService.swift
//  PHTV
//
//  Centralized app-context queries for focused app and cached characteristics.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation
import Darwin

@objcMembers
final class PHTVEventTargetContextBox: NSObject {
    let eventTargetBundleId: String?
    let focusedBundleId: String?
    let effectiveBundleId: String?
    let spotlightActive: Bool
    let appCharacteristics: PHTVAppCharacteristicsBox

    let isBrowser: Bool
    let isTerminalApp: Bool
    let isJetBrainsApp: Bool
    let isTerminalPanel: Bool
    let isCliTarget: Bool
    let postToHIDTap: Bool
    let cliTimingProfile: PHTVCliTimingProfileBox?

    init(eventTargetBundleId: String?,
         focusedBundleId: String?,
         effectiveBundleId: String?,
         spotlightActive: Bool,
         appCharacteristics: PHTVAppCharacteristicsBox,
         isBrowser: Bool,
         isTerminalApp: Bool,
         isJetBrainsApp: Bool,
         isTerminalPanel: Bool,
         isCliTarget: Bool,
         postToHIDTap: Bool,
         cliTimingProfile: PHTVCliTimingProfileBox?) {
        self.eventTargetBundleId = eventTargetBundleId
        self.focusedBundleId = focusedBundleId
        self.effectiveBundleId = effectiveBundleId
        self.spotlightActive = spotlightActive
        self.appCharacteristics = appCharacteristics
        self.isBrowser = isBrowser
        self.isTerminalApp = isTerminalApp
        self.isJetBrainsApp = isJetBrainsApp
        self.isTerminalPanel = isTerminalPanel
        self.isCliTarget = isCliTarget
        self.postToHIDTap = postToHIDTap
        self.cliTimingProfile = cliTimingProfile
    }
}

@objcMembers
final class PHTVAppContextService: NSObject {
    private static let frontmostBundleCacheDurationMs: UInt64 = 1000

    private final class FrontmostBundleStateBox: @unchecked Sendable {
        private let lock = NSLock()
        private var lastFetchTime: UInt64 = 0
        private var cachedBundleId: String?

        func read(now: UInt64, cacheDurationMs: UInt64) -> (isValid: Bool, bundleId: String?) {
            lock.lock()
            defer { lock.unlock() }

            guard lastFetchTime > 0 else {
                return (false, nil)
            }

            let elapsedMs = PHTVTimingService.elapsedMs(from: lastFetchTime, to: now)
            if elapsedMs < cacheDurationMs {
                return (true, cachedBundleId)
            }
            return (false, nil)
        }

        func store(now: UInt64, bundleId: String?) {
            lock.lock()
            lastFetchTime = now
            cachedBundleId = bundleId
            lock.unlock()
        }

        func invalidate() {
            lock.lock()
            lastFetchTime = 0
            cachedBundleId = nil
            lock.unlock()
        }
    }

    private static let frontmostBundleState = FrontmostBundleStateBox()

    private class func loadFrontmostBundleIdFromWorkspace() -> String? {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }

    private class var frontmostBundleId: String? {
        let now = mach_absolute_time()
        let snapshot = frontmostBundleState.read(now: now, cacheDurationMs: frontmostBundleCacheDurationMs)
        if snapshot.isValid {
            return snapshot.bundleId
        }

        let freshBundleId = loadFrontmostBundleIdFromWorkspace()
        frontmostBundleState.store(now: now, bundleId: freshBundleId)
        return freshBundleId
    }

    @objc(currentFrontmostBundleId)
    class func currentFrontmostBundleId() -> String? {
        frontmostBundleId
    }

    @objc(invalidateFrontmostBundleCache)
    class func invalidateFrontmostBundleCache() {
        frontmostBundleState.invalidate()
    }

    @objc(updateFrontmostBundleCache:)
    class func updateFrontmostBundleCache(_ bundleId: String?) {
        frontmostBundleState.store(now: mach_absolute_time(), bundleId: bundleId)
    }

    private class func makeDefaultAppCharacteristics() -> PHTVAppCharacteristicsBox {
        PHTVAppCharacteristicsBox(
            isSpotlightLike: false,
            needsPrecomposedBatched: false,
            needsStepByStep: false,
            containsUnicodeCompound: false,
            isSafari: false
        )
    }

    @objc(defaultAppCharacteristics)
    class func defaultAppCharacteristics() -> PHTVAppCharacteristicsBox {
        makeDefaultAppCharacteristics()
    }

    @objc(spotlightActiveSkippingAccessibility:)
    class func spotlightActive(skippingAccessibility skipAccessibility: Bool) -> Bool {
        guard !skipAccessibility else {
            return false
        }
        return PHTVSpotlightDetectionService.isSpotlightActive()
    }

    @objc(bundleIdFromPID:skipAccessibility:)
    class func bundleId(fromPID pid: Int32, skipAccessibility: Bool) -> String? {
        PHTVCacheStateService.bundleIdFromPID(pid, skipAccessibility: skipAccessibility)
    }

    @objc(shouldDisableVietnameseForBundleId:)
    class func shouldDisableVietnamese(forBundleId bundleId: String?) -> Bool {
        PHTVAppDetectionService.shouldDisableVietnamese(bundleId)
    }

    @objc(needsNiceSpaceForBundleId:)
    class func needsNiceSpace(forBundleId bundleId: String?) -> Bool {
        PHTVAppDetectionService.needsNiceSpace(bundleId)
    }

    @objc(focusedBundleIdSkippingAccessibility:cacheDurationMs:)
    class func focusedBundleId(skippingAccessibility skipAccessibility: Bool, cacheDurationMs: UInt64) -> String? {
        focusedBundleId(skippingAccessibility: skipAccessibility, cacheDurationMs: cacheDurationMs, spotlightAlreadyChecked: false)
    }

    private class func focusedBundleId(skippingAccessibility skipAccessibility: Bool,
                                       cacheDurationMs: UInt64,
                                       spotlightAlreadyChecked: Bool) -> String? {
        guard !skipAccessibility else {
            return frontmostBundleId
        }

        let now = mach_absolute_time()
        let lastCheck = PHTVCacheStateService.lastSpotlightCheckTime()
        let cachedBundleId = PHTVCacheStateService.cachedFocusedBundleId()

        let elapsedMs = PHTVTimingService.elapsedMs(from: lastCheck, to: now)
        if elapsedMs < cacheDurationMs, lastCheck > 0, let cachedBundleId {
            return cachedBundleId
        }

        if !spotlightAlreadyChecked {
            _ = PHTVSpotlightDetectionService.isSpotlightActive()
        }
        return PHTVCacheStateService.cachedFocusedBundleId() ?? frontmostBundleId
    }

    @objc(appCharacteristicsForBundleId:maxAgeMs:)
    class func appCharacteristics(forBundleId bundleId: String?, maxAgeMs: UInt64) -> PHTVAppCharacteristicsBox? {
        guard let bundleId, !bundleId.isEmpty else {
            return nil
        }

        let invalidationReason = PHTVCacheStateService.prepareAppCharacteristicsCache(
            forBundleId: bundleId,
            maxAgeMs: maxAgeMs
        )

#if DEBUG
        if invalidationReason == 1 {
            NSLog("[Cache] App switched to %@, invalidating app characteristics cache", bundleId)
        } else if invalidationReason == 2 {
            NSLog("[Cache] 10s elapsed, invalidating cache for browser responsiveness")
        }
#endif

        if let box = PHTVCacheStateService.appCharacteristics(forBundleId: bundleId) {
            return box
        }

        let profile = PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
        let box = PHTVAppCharacteristicsBox(
            isSpotlightLike: profile.isSpotlightLike,
            needsPrecomposedBatched: profile.needsPrecomposedBatched,
            needsStepByStep: profile.needsStepByStep,
            containsUnicodeCompound: profile.containsUnicodeCompound,
            isSafari: profile.isSafari
        )

        PHTVCacheStateService.setAppCharacteristics(
            forBundleId: bundleId,
            isSpotlightLike: box.isSpotlightLike,
            needsPrecomposedBatched: box.needsPrecomposedBatched,
            needsStepByStep: box.needsStepByStep,
            containsUnicodeCompound: box.containsUnicodeCompound,
            isSafari: box.isSafari
        )

        return box
    }

    /// The app the keys go to. Usually the app the key event names. A
    /// Spotlight-style search field is found through Accessibility, and so is
    /// an overlay panel such as Slidepad: when its page holds the focus, it is
    /// the target even if the event names the app underneath.
    class func effectiveBundleId(eventTarget: String?, focused: String?, spotlightActive: Bool) -> String? {
        if spotlightActive, let focused {
            return focused
        }
        if let focused, focused != eventTarget, PHTVAppDetectionService.isOverlayPanelApp(focused) {
            return focused
        }
        return eventTarget ?? focused
    }

    @objc(eventTargetContextForEventTargetPid:skipAccessibility:spotlightCacheDurationMs:appCharacteristicsMaxAgeMs:)
    class func eventTargetContext(forEventTargetPid eventTargetPid: Int32,
                                  skipAccessibility: Bool,
                                  spotlightCacheDurationMs: UInt64,
                                  appCharacteristicsMaxAgeMs: UInt64) -> PHTVEventTargetContextBox {
        let eventTargetBundleId = eventTargetPid > 0 ? bundleId(fromPID: eventTargetPid, skipAccessibility: skipAccessibility) : nil
        let spotlightActive = spotlightActive(skippingAccessibility: skipAccessibility)
        let focusedBundleId = focusedBundleId(
            skippingAccessibility: skipAccessibility,
            cacheDurationMs: spotlightCacheDurationMs,
            spotlightAlreadyChecked: true
        )
        let effectiveBundleId = Self.effectiveBundleId(
            eventTarget: eventTargetBundleId,
            focused: focusedBundleId,
            spotlightActive: spotlightActive)

        let appCharacteristics = appCharacteristics(forBundleId: effectiveBundleId, maxAgeMs: appCharacteristicsMaxAgeMs)
            ?? defaultAppCharacteristics()

        let isTargetBrowser = eventTargetBundleId.map(PHTVAppDetectionService.isBrowserApp(_:)) ?? false
        let isEffectiveBrowser = effectiveBundleId.map(PHTVAppDetectionService.isBrowserApp(_:)) ?? false
        let isBrowser = isTargetBrowser || isEffectiveBrowser

        let isTerminalApp = effectiveBundleId.map(PHTVAppDetectionService.isTerminalApp(_:)) ?? false
        let isJetBrainsApp = effectiveBundleId.map(PHTVAppDetectionService.isJetBrainsApp(_:)) ?? false
        let isTerminalPanel = (!skipAccessibility && !isTerminalApp)
            ? PHTVAccessibilityService.isTerminalPanelFocused()
            : false
        let canContainClaudeCodeSession = isTerminalApp || isTerminalPanel
        let isClaudeCodeSession = (!skipAccessibility && canContainClaudeCodeSession)
            ? PHTVAccessibilityService.isClaudeCodeSessionFocused()
            : false
        let compatibilityProfile = PHTVCompatibilityProfileResolver.resolve(
            forBundleId: effectiveBundleId,
            spotlightActive: spotlightActive,
            isTerminalPanel: isTerminalPanel,
            isClaudeCodeSession: isClaudeCodeSession
        )
        let isCliTarget = compatibilityProfile.isCliTarget
        let cliTimingProfile: PHTVCliTimingProfileBox? = {
            guard let profileCode = compatibilityProfile.cliProfileCode else {
                return nil
            }
            return PHTVCliProfileService.profile(forCode: profileCode)
        }()
        let postToHIDTap = compatibilityProfile.shouldPostToHIDTap

        return PHTVEventTargetContextBox(
            eventTargetBundleId: eventTargetBundleId,
            focusedBundleId: focusedBundleId,
            effectiveBundleId: effectiveBundleId,
            spotlightActive: spotlightActive,
            appCharacteristics: appCharacteristics,
            isBrowser: isBrowser,
            isTerminalApp: isTerminalApp,
            isJetBrainsApp: isJetBrainsApp,
            isTerminalPanel: isTerminalPanel,
            isCliTarget: isCliTarget,
            postToHIDTap: postToHIDTap,
            cliTimingProfile: cliTimingProfile
        )
    }
}
