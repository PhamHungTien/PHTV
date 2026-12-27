//
//  AppDelegate+AppMonitoring.swift
//  PHTV
//
//  Workspace and app monitoring.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation

private let phtvDefaultsKeyInputMethod = UserDefaultsKey.inputMethod
private let phtvDefaultsKeyExcludedApps = UserDefaultsKey.excludedApps
private let phtvDefaultsKeySendKeyStepByStepApps = UserDefaultsKey.sendKeyStepByStepApps
private let phtvDefaultsKeyUpperCaseExcludedApps = UserDefaultsKey.upperCaseExcludedApps
private let phtvDefaultsKeySendKeyStepByStep = UserDefaultsKey.sendKeyStepByStep

private let phtvNotificationInputMethodChanged = NotificationName.inputMethodChanged
private let phtvNotificationCodeTableChanged = NotificationName.codeTableChanged
private let phtvNotificationHotkeyChanged = NotificationName.hotkeyChanged
private let phtvNotificationEmojiHotkeySettingsChanged = NotificationName.emojiHotkeySettingsChanged
private let phtvNotificationLanguageChangedFromSwiftUI = NotificationName.languageChangedFromSwiftUI
private let phtvNotificationSettingsChanged = NotificationName.phtvSettingsChanged
private let phtvNotificationMacrosUpdated = NotificationName.macrosUpdated
private let phtvNotificationExcludedAppsChanged = NotificationName.excludedAppsChanged
private let phtvNotificationSendKeyStepByStepAppsChanged = NotificationName.sendKeyStepByStepAppsChanged
private let phtvNotificationUpperCaseExcludedAppsChanged = NotificationName.upperCaseExcludedAppsChanged
private let phtvNotificationLanguageChangedFromExcludedApp = NotificationName.languageChangedFromExcludedApp
private let phtvNotificationEnglishAppLockChanged = NotificationName.englishAppLockChanged
private let phtvNotificationTCCDatabaseChanged = NotificationName.tccDatabaseChanged
private let phtvNotificationApplicationDidBecomeActive = NSApplication.didBecomeActiveNotification
private let phtvSpotlightInvalidationDedupMs: UInt64 = 30
private let phtvSpotlightBundleIdentifier = "com.apple.Spotlight"
private let phtvEmojiHotkeyWakeRefreshDelays: [TimeInterval] = [0.0, 0.3, 1.0]
private let phtvClipboardHotkeyWakeRefreshDelays: [TimeInterval] = [0.0, 0.3, 1.0]

private func phtvDecodeAppList(_ data: Data?) -> [[String: Any]]? {
    guard let data, !data.isEmpty else {
        return nil
    }

    guard let decoded = try? JSONSerialization.jsonObject(with: data, options: []),
          let appList = decoded as? [[String: Any]] else {
        return nil
    }

    return appList
}

/// Resolves the auto-capitalize exclusion scope for `bundleIdentifier`.
/// Returns nil when the app is not in the list. Entries written before the
/// scope existed have no `upperCaseScope` key and fall back to `.both`, so an
/// upgrade never changes what the user already configured.
private func phtvUpperCaseExcludeScope(
    _ appList: [[String: Any]]?,
    bundleIdentifier: String
) -> UpperCaseExcludeScope? {
    guard !bundleIdentifier.isEmpty, let appList, !appList.isEmpty else {
        return nil
    }

    for entry in appList {
        guard let candidate = entry["bundleIdentifier"] as? String,
              PHTVAppDetectionService.bundleId(bundleIdentifier, matchesAppListBundleId: candidate) else {
            continue
        }
        let rawScope = entry["upperCaseScope"] as? Int
        return rawScope.flatMap(UpperCaseExcludeScope.init(rawValue:)) ?? .both
    }

    return nil
}

private func phtvListContainsBundleIdentifier(_ appList: [[String: Any]]?, bundleIdentifier: String) -> Bool {
    guard !bundleIdentifier.isEmpty, let appList, !appList.isEmpty else {
        return false
    }

    for entry in appList {
        if let candidate = entry["bundleIdentifier"] as? String,
           PHTVAppDetectionService.bundleId(bundleIdentifier, matchesAppListBundleId: candidate) {
            return true
        }
    }

    return false
}

private func phtvEnglishBehavior(
    _ appList: [[String: Any]]?,
    bundleIdentifier: String
) -> EnglishAppBehavior? {
    guard !bundleIdentifier.isEmpty, let appList, !appList.isEmpty else {
        return nil
    }

    for entry in appList {
        guard let candidate = entry["bundleIdentifier"] as? String,
              PHTVAppDetectionService.bundleId(
                bundleIdentifier,
                matchesAppListBundleId: candidate
              ) else {
            continue
        }

        let rawBehavior = entry["englishBehavior"] as? Int
        return rawBehavior.flatMap(EnglishAppBehavior.init(rawValue:))
            ?? .switchToEnglish
    }

    return nil
}

@MainActor extension AppDelegate {
    private func bundleIdentifierForAppListChecks(frontmostBundleIdentifier: String) -> String {
        guard !frontmostBundleIdentifier.isEmpty else {
            return frontmostBundleIdentifier
        }

        _ = PHTVCacheStateService.invalidateSpotlightCache(dedupWindowMs: phtvSpotlightInvalidationDedupMs)
        guard PHTVSpotlightDetectionService.isSpotlightActive() else {
            return frontmostBundleIdentifier
        }

        if let focusedBundleIdentifier = PHTVCacheStateService.cachedFocusedBundleId(),
           !focusedBundleIdentifier.isEmpty {
            return focusedBundleIdentifier
        }

        return phtvSpotlightBundleIdentifier
    }

    private func refreshAppListContexts(forFrontmostBundleIdentifier frontmostBundleIdentifier: String,
                                        forceExcludedRecheck: Bool = false) {
        let effectiveBundleIdentifier = bundleIdentifierForAppListChecks(
            frontmostBundleIdentifier: frontmostBundleIdentifier
        )

        if forceExcludedRecheck {
            previousBundleIdentifier = nil
        }

        if effectiveBundleIdentifier != frontmostBundleIdentifier {
            NSLog(
                "[AppContext] Resolved effective app-list bundle '%@' from frontmost '%@'",
                effectiveBundleIdentifier,
                frontmostBundleIdentifier
            )
        }

        checkExcludedApp(effectiveBundleIdentifier)
        checkSendKeyStepByStepApp(effectiveBundleIdentifier)
        checkUpperCaseExcludedApp(effectiveBundleIdentifier)
    }

    private func applyFrontmostAppContext(_ bundleIdentifier: String) {
        PHTVAppContextService.updateFrontmostBundleCache(bundleIdentifier)
        PHTVAccessibilityService.ensureElectronAccessibility(forBundleId: bundleIdentifier)
        refreshAppListContexts(forFrontmostBundleIdentifier: bundleIdentifier)

        applyRememberedAppState()
    }

    /// The language and the code table of the app in front. They are choices of
    /// the user. English because of an app rule or a keyboard in another script
    /// is not, so nothing is remembered or changed then.
    func applyRememberedAppState() {
        guard !isInExcludedApp, !isInNonLatinInputSource, PHTVManager.isInited() else { return }
        PHTVManager.notifyActiveAppChanged()
    }

    func syncCurrentFrontmostAppContext(reason: String, forceExcludedRecheck: Bool = false) {
        guard let bundleIdentifier = PHTVAppContextService.currentFrontmostBundleId(),
              !bundleIdentifier.isEmpty else {
            PHTVAppContextService.invalidateFrontmostBundleCache()
            publishTypingPermissionState()
            return
        }

        if forceExcludedRecheck {
            previousBundleIdentifier = nil
        }

        applyFrontmostAppContext(bundleIdentifier)
        publishTypingPermissionState(frontmostBundleId: bundleIdentifier)
        NSLog("[AppContext] Synced frontmost app context (%@): %@", reason, bundleIdentifier)
    }

    private func refreshEmojiHotkeyRegistration(reason: String, settledRetries: Bool) {
        let delays = settledRetries ? phtvEmojiHotkeyWakeRefreshDelays : [0.0]
        for delay in delays {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                EmojiHotkeyBridge.refreshEmojiHotkeyRegistration()
            }
        }
#if DEBUG
        NSLog("[EmojiHotkey] Scheduled refresh (%@), retries=%@", reason, settledRetries ? "YES" : "NO")
#endif
    }

    private func refreshClipboardHotkeyRegistration(reason: String, settledRetries: Bool) {
        let delays = settledRetries ? phtvClipboardHotkeyWakeRefreshDelays : [0.0]
        for delay in delays {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                ClipboardHotkeyBridge.refreshClipboardHotkeyRegistration()
            }
        }
#if DEBUG
        NSLog("[ClipboardHotkey] Scheduled refresh (%@), retries=%@", reason, settledRetries ? "YES" : "NO")
#endif
    }

    @objc func handleExcludedAppsChanged(_ notification: Notification) {
        _ = notification
        if let bundleIdentifier = PHTVAppContextService.currentFrontmostBundleId(),
           !bundleIdentifier.isEmpty {
            refreshAppListContexts(
                forFrontmostBundleIdentifier: bundleIdentifier,
                forceExcludedRecheck: true
            )
        }
    }

    @objc func handleSendKeyStepByStepAppsChanged(_ notification: Notification) {
        _ = notification
        if let bundleIdentifier = PHTVAppContextService.currentFrontmostBundleId(),
           !bundleIdentifier.isEmpty {
            refreshAppListContexts(forFrontmostBundleIdentifier: bundleIdentifier)
        }
    }

    @objc func handleUpperCaseExcludedAppsChanged(_ notification: Notification) {
        _ = notification
        if let bundleIdentifier = PHTVAppContextService.currentFrontmostBundleId(),
           !bundleIdentifier.isEmpty {
            refreshAppListContexts(forFrontmostBundleIdentifier: bundleIdentifier)
        }
    }

    @objc func receiveWakeNote(_ note: Notification) {
        _ = note
        StatusBarMenuManager.shared.recoverAfterSystemTransition()
        PHTVCacheStateService.invalidatePIDCache()
        PHTVCacheStateService.invalidateAppCharacteristicsCache()
        PHTVAccessibilityService.invalidateContextDetectionCaches()
        _ = PHTVManager.stopEventTap()
        publishTypingPermissionState(eventTapReady: false)

        let initSucceeded = PHTVManager.initEventTap()
        let eventTapReady = initSucceeded && PHTVManager.isEventTapEnabled()
        publishTypingPermissionState(eventTapReady: eventTapReady)
        startInputSourceMonitoring()
        // Keep polling after wake so the tap is recreated as soon as
        // possible instead of waiting for the 20-second permission
        // monitor or another lifecycle event (issue #230).
        startHealthCheckMonitoring()
        syncCurrentFrontmostAppContext(reason: "didWake", forceExcludedRecheck: true)

        refreshEmojiHotkeyRegistration(reason: "didWake", settledRetries: true)
        refreshClipboardHotkeyRegistration(reason: "didWake", settledRetries: true)
        requestEventTapRecovery(reason: "didWake", force: true)
        refreshMacrosIfSystemTextReplacementsChanged(resetSession: true)
    }

    @objc func receiveSleepNote(_ note: Notification) {
        _ = note
        StatusBarMenuManager.shared.prepareForSystemTransition()
        PHTVStandInTypist.shared.handBackNow(reason: "sleep")
        cancelEventTapRecovery(reason: "willSleep")
        // Keep the health check scheduled: its timer pauses during sleep and
        // resumes on wake, so the tap comes back even if macOS never delivers
        // the wake notification (issue #238).
        _ = PHTVManager.stopEventTap()
        publishTypingPermissionState(eventTapReady: false)
    }

    /// Display sleep is not system sleep: the tap keeps working, so leave it
    /// in place. Stopping it here made typing depend on receiving the matching
    /// screensDidWake notification.
    @objc func receiveScreensDidSleep(_ note: Notification) {
        _ = note
        NSLog("[EventTap] Displays asleep — keeping the event tap installed")
    }

    /// The next thing typed is the password that unlocks the Mac.
    @objc func receiveScreenLocked(_ note: Notification) {
        _ = note
        PHTVStandInTypist.shared.handBackNow(reason: "screen locked")
    }

    @objc func receiveScreenUnlocked(_ note: Notification) {
        _ = note
        startHealthCheckMonitoring()
        requestEventTapRecovery(reason: "screenUnlocked", force: true)
        Task { @MainActor in
            await PHTVEventTapService.verifyTapThreadHealth()
        }
    }

    @objc func receiveSessionResignActive(_ note: Notification) {
        _ = note
        NSLog("[Session] Did resign active — suspending event tap")
        StatusBarMenuManager.shared.prepareForSystemTransition()
        PHTVStandInTypist.shared.handBackNow(reason: "another user")
        cancelEventTapRecovery(reason: "sessionResignActive")
        // Monitoring stays on. The health check skips work while another
        // session owns the console and restores the tap when this session is
        // back, even if sessionDidBecomeActive is never delivered.
        _ = PHTVManager.stopEventTap()
        publishTypingPermissionState(eventTapReady: false)
        ClipboardMonitor.shared.stopMonitoring()
    }

    @objc func receiveSessionBecomeActive(_ note: Notification) {
        _ = note
        NSLog("[Session] Did become active — resuming event tap and monitoring")
        StatusBarMenuManager.shared.recoverAfterSystemTransition()
        PHTVCacheStateService.invalidatePIDCache()
        PHTVCacheStateService.invalidateAppCharacteristicsCache()
        PHTVAccessibilityService.invalidateContextDetectionCaches()
        _ = PHTVManager.stopEventTap()
        publishTypingPermissionState(eventTapReady: false)

        let initSucceeded = PHTVManager.initEventTap()
        let eventTapReady = initSucceeded && PHTVManager.isEventTapEnabled()
        publishTypingPermissionState(eventTapReady: eventTapReady)
        startInputSourceMonitoring()
        startAccessibilityMonitoring()
        // Keep polling after session became active so the health monitor
        // verifies and restores the event tap if needed.
        startHealthCheckMonitoring()
        syncCurrentFrontmostAppContext(reason: "sessionBecomeActive", forceExcludedRecheck: true)
        refreshEmojiHotkeyRegistration(reason: "sessionBecomeActive", settledRetries: true)
        refreshClipboardHotkeyRegistration(reason: "sessionBecomeActive", settledRetries: true)
        requestEventTapRecovery(reason: "sessionBecomeActive", force: true)
        refreshMacrosIfSystemTextReplacementsChanged(resetSession: true)
        SparkleManager.shared().resumeUpdateChecksAfterSessionBecameActive()

        if AppState.shared.enableClipboardHistory {
            ClipboardMonitor.shared.startMonitoring()
        }
    }

    @objc func handleApplicationDidBecomeActive(_ note: Notification) {
        _ = note
        // This notification can be the only resume signal after some macOS
        // 27 transitions. Re-arm the watchdog even if the workspace session
        // notification was missed.
        startHealthCheckMonitoring()
        refreshEmojiHotkeyRegistration(reason: "didBecomeActive", settledRetries: false)
        refreshClipboardHotkeyRegistration(reason: "didBecomeActive", settledRetries: false)
        requestEventTapRecovery(reason: "didBecomeActive")
        refreshMacrosIfSystemTextReplacementsChanged(resetSession: true)
    }

    @objc func receiveActiveSpaceChanged(_ note: Notification) {
        _ = note
        PHTVManager.requestNewSession()
    }

    @objc func activeAppChanged(_ note: Notification) {
        // Also cover switching away and back without any intervening typing.
        PHTVTextFocusSessionService.clear()
        let activeApp = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        let bundleIdentifier = activeApp?.bundleIdentifier

        if let bundleIdentifier, !bundleIdentifier.isEmpty {
            applyFrontmostAppContext(bundleIdentifier)
        } else {
            PHTVAppContextService.invalidateFrontmostBundleCache()
            // An app without an identifier is on no list, so the rule of the
            // app before it ends here.
            refreshAppListContexts(forFrontmostBundleIdentifier: "pid.\(activeApp?.processIdentifier ?? 0)")
        }
        PHTVStandInTypist.shared.check()
    }

    @objc func checkExcludedApp(_ bundleIdentifier: String) {
        if bundleIdentifier.isEmpty || bundleIdentifier == previousBundleIdentifier {
            return
        }

        let excludedApps = phtvDecodeAppList(UserDefaults.standard.data(forKey: phtvDefaultsKeyExcludedApps))
        let englishBehavior = phtvEnglishBehavior(
            excludedApps,
            bundleIdentifier: bundleIdentifier
        )
        let isExcluded = englishBehavior != nil

        let currentLanguage = Int(PHTVManager.currentLanguage())

        if let englishBehavior, !isInExcludedApp {
            savedLanguageBeforeExclusion = currentLanguage
            isInExcludedApp = true
            activeEnglishAppBehavior = englishBehavior
            PHTVManager.setEnglishLanguageLocked(englishBehavior == .lockEnglish)

            if currentLanguage != 0 {
                PHTVManager.setCurrentLanguage(0)
                PHTVTemporarySettings.set(0, forKey: phtvDefaultsKeyInputMethod)
                PHTVManager.requestNewSession()
                fillData()

                NSLog(
                    "[EnglishAppRule] Entered '%@' - switched to English (%@)",
                    bundleIdentifier,
                    englishBehavior.displayName
                )

                NotificationCenter.default.post(name: phtvNotificationLanguageChangedFromExcludedApp,
                                                object: NSNumber(value: 0))
            } else {
                NSLog(
                    "[EnglishAppRule] Entered '%@' already in English (%@)",
                    bundleIdentifier,
                    englishBehavior.displayName
                )
            }

            NotificationCenter.default.post(
                name: phtvNotificationEnglishAppLockChanged,
                object: NSNumber(value: englishBehavior == .lockEnglish)
            )
        } else if !isExcluded && isInExcludedApp {
            isInExcludedApp = false
            activeEnglishAppBehavior = .switchToEnglish
            PHTVManager.setEnglishLanguageLocked(false)

            if savedLanguageBeforeExclusion == 1,
               currentLanguage == 0,
               !isInNonLatinInputSource {
                PHTVManager.setCurrentLanguage(1)
                UserDefaults.standard.set(1, forKey: phtvDefaultsKeyInputMethod)
                PHTVTemporarySettings.end(forKey: phtvDefaultsKeyInputMethod)
                PHTVManager.requestNewSession()
                fillData()

                NSLog("[EnglishAppRule] Left English-rule app for '%@' - restored Vietnamese mode", bundleIdentifier)

                NotificationCenter.default.post(name: phtvNotificationLanguageChangedFromExcludedApp,
                                                object: NSNumber(value: 1))
            } else if savedLanguageBeforeExclusion == 1, currentLanguage == 0 {
                // The keyboard now in use still asks for English. Vietnamese
                // comes back with a Latin keyboard.
                savedLanguageBeforeNonLatin = 1
            } else {
                NSLog("[EnglishAppRule] Left English-rule app for '%@' - staying in English", bundleIdentifier)
            }

            NotificationCenter.default.post(
                name: phtvNotificationEnglishAppLockChanged,
                object: NSNumber(value: false)
            )
        } else if let englishBehavior, isInExcludedApp {
            let wasLocked = PHTVManager.isEnglishLanguageLocked()
            activeEnglishAppBehavior = englishBehavior
            let shouldLock = englishBehavior == .lockEnglish
            PHTVManager.setEnglishLanguageLocked(shouldLock)

            if currentLanguage != 0 {
                PHTVManager.setCurrentLanguage(0)
                PHTVTemporarySettings.set(0, forKey: phtvDefaultsKeyInputMethod)
                PHTVManager.requestNewSession()
                fillData()
                NotificationCenter.default.post(
                    name: phtvNotificationLanguageChangedFromExcludedApp,
                    object: NSNumber(value: 0)
                )
            }

            if wasLocked != shouldLock {
                NotificationCenter.default.post(
                    name: phtvNotificationEnglishAppLockChanged,
                    object: NSNumber(value: shouldLock)
                )
            }
            NSLog(
                "[EnglishAppRule] Applied '%@' to '%@'",
                englishBehavior.displayName,
                bundleIdentifier
            )
        }

        previousBundleIdentifier = bundleIdentifier
    }

    @objc func checkSendKeyStepByStepApp(_ bundleIdentifier: String) {
        if bundleIdentifier.isEmpty {
            return
        }

        let appList = phtvDecodeAppList(UserDefaults.standard.data(forKey: phtvDefaultsKeySendKeyStepByStepApps))
        let isInList = phtvListContainsBundleIdentifier(appList, bundleIdentifier: bundleIdentifier)
        let sendKeyStepByStepEnabled = PHTVManager.isSendKeyStepByStepEnabled()

        if isInList && !isInSendKeyStepByStepApp {
            savedSendKeyStepByStepBeforeApp = sendKeyStepByStepEnabled
            isInSendKeyStepByStepApp = true

            if !sendKeyStepByStepEnabled {
                PHTVManager.setSendKeyStepByStepEnabled(true)
                PHTVTemporarySettings.set(1, forKey: phtvDefaultsKeySendKeyStepByStep)
                NSLog("[SendKeyStepByStepApp] Entered app '%@' - enabled send key step by step", bundleIdentifier)
            } else {
                NSLog("[SendKeyStepByStepApp] Entered app '%@' - already enabled", bundleIdentifier)
            }
        } else if !isInList && isInSendKeyStepByStepApp {
            isInSendKeyStepByStepApp = false
            PHTVTemporarySettings.end(forKey: phtvDefaultsKeySendKeyStepByStep)

            if !savedSendKeyStepByStepBeforeApp && sendKeyStepByStepEnabled {
                PHTVManager.setSendKeyStepByStepEnabled(false)
                UserDefaults.standard.set(false, forKey: phtvDefaultsKeySendKeyStepByStep)
                NSLog("[SendKeyStepByStepApp] Left step-by-step app (now in '%@') - disabled send key step by step", bundleIdentifier)
            } else {
                NSLog("[SendKeyStepByStepApp] Left step-by-step app (now in '%@') - keeping send key step by step state", bundleIdentifier)
            }
        } else if isInList && isInSendKeyStepByStepApp {
            NSLog("[SendKeyStepByStepApp] Moved to another app in list '%@' - keeping enabled", bundleIdentifier)
        }
    }

    @objc func checkUpperCaseExcludedApp(_ bundleIdentifier: String) {
        if bundleIdentifier.isEmpty {
            return
        }

        let appList = phtvDecodeAppList(UserDefaults.standard.data(forKey: phtvDefaultsKeyUpperCaseExcludedApps))
        let scope = phtvUpperCaseExcludeScope(appList, bundleIdentifier: bundleIdentifier)
        PHTVManager.setUpperCaseExcludeScope(PHTVUpperCaseExclusion.runtimeValue(for: scope))

        if let scope {
            NSLog("[UpperCaseExcludedApp] App '%@' excluded from auto-capitalize (scope: %@)",
                  bundleIdentifier, scope.displayName)
        }
    }

    @objc func registerSupportedNotification() {
#if DEBUG
        NSLog("[AppMonitoring] registerSupportedNotification registering observers")
#endif

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        monitoringNotificationTasks.forEach { $0.cancel() }
        monitoringNotificationTasks = [
            makeNotificationTask(center: workspaceCenter, name: NSWorkspace.didWakeNotification) { appDelegate, notification in
                appDelegate.receiveWakeNote(notification)
            },
            makeNotificationTask(center: workspaceCenter, name: NSWorkspace.willSleepNotification) { appDelegate, notification in
                appDelegate.receiveSleepNote(notification)
            },
            makeNotificationTask(center: workspaceCenter, name: NSWorkspace.screensDidSleepNotification) { appDelegate, notification in
                appDelegate.receiveScreensDidSleep(notification)
            },
            makeNotificationTask(center: workspaceCenter, name: NSWorkspace.screensDidWakeNotification) { appDelegate, notification in
                appDelegate.receiveWakeNote(notification)
            },
            makeNotificationTask(center: workspaceCenter, name: NSWorkspace.sessionDidResignActiveNotification) { appDelegate, notification in
                appDelegate.receiveSessionResignActive(notification)
            },
            makeNotificationTask(center: workspaceCenter, name: NSWorkspace.sessionDidBecomeActiveNotification) { appDelegate, notification in
                appDelegate.receiveSessionBecomeActive(notification)
            },
            makeNotificationTask(center: workspaceCenter, name: NSWorkspace.activeSpaceDidChangeNotification) { appDelegate, notification in
                appDelegate.receiveActiveSpaceChanged(notification)
            },
            makeNotificationTask(center: workspaceCenter, name: NSWorkspace.didActivateApplicationNotification) { appDelegate, notification in
                appDelegate.activeAppChanged(notification)
            },
            makeNotificationTask(
                center: DistributedNotificationCenter.default(),
                name: Notification.Name("com.apple.screenIsLocked")
            ) { appDelegate, notification in
                appDelegate.receiveScreenLocked(notification)
            },
            makeNotificationTask(
                center: DistributedNotificationCenter.default(),
                name: Notification.Name("com.apple.screenIsUnlocked")
            ) { appDelegate, notification in
                appDelegate.receiveScreenUnlocked(notification)
            }
        ]

        let center = NotificationCenter.default
        monitoringNotificationTasks += [
            makeNotificationTask(center: center, name: phtvNotificationInputMethodChanged) { appDelegate, notification in
                appDelegate.onInputMethodChangedFromSwiftUI(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationCodeTableChanged) { appDelegate, notification in
                appDelegate.onCodeTableChangedFromSwiftUI(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationHotkeyChanged) { appDelegate, notification in
                appDelegate.handleHotkeyChanged(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationEmojiHotkeySettingsChanged) { appDelegate, notification in
                appDelegate.handleEmojiHotkeySettingsChanged(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationTCCDatabaseChanged) { appDelegate, notification in
                appDelegate.handleTCCDatabaseChanged(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationSettingsChanged) { appDelegate, notification in
                appDelegate.handleSettingsChanged(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationMacrosUpdated) { appDelegate, notification in
                appDelegate.handleMacrosUpdated(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationExcludedAppsChanged) { appDelegate, notification in
                appDelegate.handleExcludedAppsChanged(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationSendKeyStepByStepAppsChanged) { appDelegate, notification in
                appDelegate.handleSendKeyStepByStepAppsChanged(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationUpperCaseExcludedAppsChanged) { appDelegate, notification in
                appDelegate.handleUpperCaseExcludedAppsChanged(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationApplicationDidBecomeActive) { appDelegate, notification in
                appDelegate.handleApplicationDidBecomeActive(notification)
            },
            makeNotificationTask(center: center, name: phtvNotificationLanguageChangedFromSwiftUI) { appDelegate, notification in
                appDelegate.handleLanguageChangedFromSwiftUI(notification)
            },
            makeNotificationTask(center: center, name: UserDefaults.didChangeNotification) { appDelegate, notification in
                appDelegate.handleUserDefaultsDidChange(notification)
            }
        ]

        registerSparkleObservers()
    }
}
