//
//  AppDelegate+Lifecycle.swift
//  PHTV
//
//  Application lifecycle coordination.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import ApplicationServices
import Darwin
import Foundation

private let phtvDefaultsKeyShowIconOnDock = "vShowIconOnDock"
private let phtvDefaultsKeyNonFirstTime = "NonFirstTime"
private let phtvDefaultsKeyInitialToolTipDelay = "NSInitialToolTipDelay"

private let phtvNotificationApplicationWillTerminate = NotificationName.applicationWillTerminate

private func phtvProcessOwnerUID(_ pid: pid_t) -> uid_t? {
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    let result = mib.withUnsafeMutableBufferPointer { pointer in
        sysctl(pointer.baseAddress, u_int(pointer.count), &info, &size, nil, 0)
    }
    guard result == 0, size >= MemoryLayout<kinfo_proc>.stride else { return nil }
    return info.kp_eproc.e_ucred.cr_uid
}

private func phtvShouldTerminateExistingInstance(_ app: NSRunningApplication, currentBundleID: String?) -> Bool {
    guard app.bundleIdentifier == currentBundleID,
          app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
        return false
    }
    guard let ownerUID = phtvProcessOwnerUID(app.processIdentifier) else { return false }
    return ownerUID == getuid()
}

func phtvIsRunningUnderXCTest() -> Bool {
    #if PHTV_TEST_HOST
    return true
    #else
    let environment = ProcessInfo.processInfo.environment
    return environment["PHTV_RUNNING_XCTEST"] == "1"
        || environment["XCTestConfigurationFilePath"] != nil
        || NSClassFromString("XCTestCase") != nil
        || NSClassFromString("XCTest.XCTestCase") != nil
    #endif
}

@MainActor @objc extension AppDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = notification
        NSLog("🔴🔴🔴 [AppDelegate] applicationDidFinishLaunching STARTED 🔴🔴🔴")

        lastInputMethod = -1
        lastCodeTable = -1
        isUpdatingUI = false

        savedLanguageBeforeExclusion = 0
        previousBundleIdentifier = nil
        isInExcludedApp = false
        activeEnglishAppBehavior = .switchToEnglish
        PHTVManager.setEnglishLanguageLocked(false)

        savedSendKeyStepByStepBeforeApp = false
        isInSendKeyStepByStepApp = false

        isUpdatingLanguage = false
        isUpdatingInputType = false
        isUpdatingCodeTable = false

        SettingsBootstrap.registerDefaults()

        if phtvIsRunningUnderXCTest() {
            setupSwiftUIBridge()
            NSLog("[AppDelegate] XCTest host mode: skipping app launch side effects")
            return
        }

        let launchReason = PHTVLaunchReason.current()
        PHTVPublicLog.runtime.notice("[Launch] \(String(describing: launchReason), privacy: .public)")
        if !launchReason.showsSettings {
            SettingsWindowHelper.closeWindowOpenedAtLaunch()
        }

        // Before anything asks macOS for a permission or adds a login item:
        // both belong to the copy that stays.
        if PHTVInstaller.offerMoveIfNeeded() { return }

        PHTVStandInTypist.shared.handBackEarlierLoan()

        let defaults = UserDefaults.standard
        let isFirstLaunch = !defaults.bool(forKey: phtvDefaultsKeyNonFirstTime)
        let axTrustedAtLaunch = PHTVTypingPermission.isTrusted()
        needsRelaunchAfterPermission = !axTrustedAtLaunch
        if needsRelaunchAfterPermission {
            NSLog(
                "[Accessibility] App launched without the typing permission (%@)",
                PHTVTypingPermission.grant().rawValue
            )
        }

        // Set up NSStatusItem + NSMenu (replaces SwiftUI MenuBarExtra for proper submenu hover).
        StatusBarMenuManager.shared.setup()

        registerSupportedNotification()

        defaults.set(50, forKey: phtvDefaultsKeyInitialToolTipDelay)

        let runningApps = NSWorkspace.shared.runningApplications
        let currentBundleID = Bundle.main.bundleIdentifier

        for app in runningApps where phtvShouldTerminateExistingInstance(app, currentBundleID: currentBundleID) {
            NSLog("Found existing instance (PID: %d), terminating it...", app.processIdentifier)
            app.terminate()
            break
        }

        let showDockIcon = defaults.bool(forKey: phtvDefaultsKeyShowIconOnDock)
        NSApp.setActivationPolicy(showDockIcon ? .regular : .accessory)

        setupSwiftUIBridge()
        PHTVSheetQuitPolicy.start()
        bootstrapSparkleUpdates()

        initEnglishWordDictionary()
        loadRuntimeSettingsFromUserDefaults()
        // Resolve the keyboard-layout mapping here, on the main thread: the
        // event-tap thread must never touch Carbon TSM (issue #208).
        PHTVHotkeyService.prewarmLayoutCompatCache()
        // Load macros only after the runtime settings (input type, code
        // table) are in place: the lookup map prebuild targets the active
        // code table (issue #146 — macros were stale until a manual refresh).
        loadExistingMacros()
        for delay in [0.6, 1.8] {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard let self, !Task.isCancelled else { return }
                self.refreshMacrosIfSystemTextReplacementsChanged(resetSession: true)
            }
        }
        EmojiHotkeyBridge.initializeEmojiHotkeyManager()
        for delay in [0.0, 0.25, 0.8] {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                EmojiHotkeyBridge.refreshEmojiHotkeyRegistration()
            }
        }
        ClipboardHotkeyBridge.initializeClipboardHotkeyManager()
        for delay in [0.0, 0.25, 0.8] {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                ClipboardHotkeyBridge.refreshClipboardHotkeyRegistration()
            }
        }
        runHotkeyHealthCheck(reason: "launch-bootstrap")

        observeAppearanceChanges()

        Task.detached(priority: .utility) {
            let binaryIntact = PHTVBinaryIntegrityService.checkBinaryIntegrity()
            if !binaryIntact {
                NSLog("⚠️⚠️⚠️ [AppDelegate] Binary integrity check FAILED - may cause permission issues")
            }
        }

        PHTVManager.startTCCNotificationListener()
        NSLog("[TCC] Notification listener started at app launch")

        // One-shot cleanup of previous-version leftovers after an update.
        PHTVUpdateMaintenanceService.runAfterUpdateIfNeeded()

        if isFirstLaunch {
            loadDefaultConfig()
            defaults.set(1, forKey: phtvDefaultsKeyNonFirstTime)
            NSLog("[AppDelegate] First launch: loaded default config and marked NonFirstTime")
        }

        syncRunOnStartupStatus(withFirstLaunch: isFirstLaunch)

        if launchReason.showsSettings {
            SettingsWindowHelper.openSettingsAfterLaunch()
        }

        if !axTrustedAtLaunch {
            runHotkeyHealthCheck(reason: "launch-missing-typing-permission")
            publishTypingPermissionState(eventTapReady: false)
            startAccessibilityMonitoring()
            stopHealthCheckMonitoring()
            askForMissingPermissionAtLaunch()
            return
        }

        Task { @MainActor [weak self] in
            await Task.yield()
            guard let self else {
                return
            }

            if !PHTVManager.initEventTap() {
                self.publishTypingPermissionState(eventTapReady: false)
                self.startAccessibilityMonitoring(withInterval: 1.0, resetState: false)
                self.startHealthCheckMonitoring()
                self.openSettingsIfTypingStaysOff()
            } else {
                NSLog("[EventTap] Initialized successfully")
                self.startAccessibilityMonitoring()
                self.startHealthCheckMonitoring()
                self.startInputSourceMonitoring()
                EmojiHotkeyBridge.refreshEmojiHotkeyRegistration()
                ClipboardHotkeyBridge.refreshClipboardHotkeyRegistration()
                self.publishTypingPermissionState(eventTapReady: true)
                self.syncCurrentFrontmostAppContext(reason: "launch", forceExcludedRecheck: true)
            }

            self.runHotkeyHealthCheck(reason: "launch-after-eventtap-init")
            self.requestEventTapRecovery(reason: "launch", force: true)
            self.setQuickConvertString()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep the app alive as a menu bar agent when the settings window is closed.
        return false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        _ = sender
        _ = flag

        openSettingsOnceInFront()
        // SwiftUI would open the window by itself.
        return false
    }

    /// Opening PHTV again brings it to the front. Tools can also open it in
    /// the background, and then nobody asked for the window.
    private func openSettingsOnceInFront() {
        Task { @MainActor [weak self] in
            for _ in 0..<10 where !NSApp.isActive {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard NSApp.isActive else { return }
            self?.onControlPanelSelected()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        _ = notification

        AppState.shared.flushPendingSettingsForTermination()
        PHTVStandInTypist.shared.handBackNow(reason: "PHTV quits")
        permissionGuidancePresentationTask?.cancel()
        permissionGuidancePresentationTask = nil
        cancelEventTapRecovery(reason: "applicationWillTerminate")
        cancelManagedNotificationTasks()
        stopInputSourceMonitoring()
        stopAccessibilityMonitoring()
        stopHealthCheckMonitoring()


        NotificationCenter.default.post(name: phtvNotificationApplicationWillTerminate, object: nil)
    }
}
