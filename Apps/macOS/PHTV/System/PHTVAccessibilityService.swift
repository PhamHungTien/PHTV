//
//  PHTVAccessibilityService.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import ApplicationServices
import os

enum PHTVAccessibilityService {
    // MARK: - Electron

    private static let openedElectronApps = OSAllocatedUnfairLock(initialState: Set<pid_t>())

    /// Electron describes its pages only once an assistive app asks for it.
    /// Without that nothing in Notion says what is a code block. Called when
    /// another app comes to the front, asks once for each process.
    static func ensureElectronAccessibility(forBundleId bundleId: String?) {
        guard PHTVAXQueryGate.isPermitted, PHTVAppDetectionService.isNotionApp(bundleId), let bundleId else { return }
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleId) {
            let pid = app.processIdentifier
            guard pid > 0, openedElectronApps.withLock({ $0.insert(pid).inserted }) else { continue }
            let result = AXUIElementSetAttributeValue(
                AXUIElementCreateApplication(pid), "AXManualAccessibility" as CFString, kCFBooleanTrue)
            // It may still be starting. The next time it comes to the front is
            // soon enough.
            if result != .success { _ = openedElectronApps.withLock { $0.remove(pid) } }
        }
    }

    // MARK: - Permission

    /// Opens System Settings at the typing permission. Asking first makes
    /// macOS list PHTV there: with a switch, or under "Recently Requested"
    /// in the + menu since 27.3.
    static func openAccessibilityPreferences() {
        PHTVTypingPermission.request()
        openSystemSettings(urlStrings: accessibilitySettingsURLs)
    }

    static let canResetPermissionEntry = true

    /// Forgets the permission macOS stored for PHTV. Only for someone who
    /// asks for it: the entry may be fine and macOS merely slow to answer.
    static func resetPermissionEntry() {
        _ = PHTVTCCMaintenanceService.resetAccessibilityEntry()
    }

    private static let accessibilitySettingsURLs = [
        "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility",
        "x-apple.systempreferences:com.apple.preference.security",
        "x-apple.systempreferences:com.apple.preference.universalaccess"
    ]

    private static func openSystemSettings(urlStrings: [String]) {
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
