//
//  SparkleManager.swift
//  PHTV
//
//  Lightweight Sparkle wrapper using native Sparkle behavior.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation
import Sparkle

@MainActor
@objcMembers
final class SparkleManager: NSObject {
    private static let sharedInstance = SparkleManager()
    private static let updaterDelegate = SparkleUpdaterDelegate()
    private static let userDriverDelegate = SparkleUserDriverDelegate()

    @objc(shared)
    class func shared() -> SparkleManager {
        sharedInstance
    }

    private lazy var userDriver = PHSilentUserDriver(
        hostBundle: .main,
        delegate: SparkleManager.userDriverDelegate
    )

    @objc private(set) lazy var updater: SPUUpdater = {
        let updater = SPUUpdater(
            hostBundle: .main,
            applicationBundle: .main,
            userDriver: userDriver,
            delegate: SparkleManager.updaterDelegate
        )
        configureAutomaticInstallPreferences(on: updater)

        do {
            try updater.start()
        } catch {
            NSLog("[Sparkle] Failed to start updater: %@", error.localizedDescription)
        }

        return updater
    }()

    override init() {
        super.init()
        guard PHTVBuildInfo.updatesEnabled else {
            NSLog("[Sparkle] Manager initialized with updates disabled for Debug build")
            return
        }

        UserDefaults.standard.enforceStableUpdateChannel()
        _ = updater
        NSLog(
            "[Sparkle] Initialized with SPUUpdater + auto-install user driver (checks=%@ downloads=%@ interval=%.0f)",
            updater.automaticallyChecksForUpdates ? "YES" : "NO",
            updater.automaticallyDownloadsUpdates ? "YES" : "NO",
            updater.updateCheckInterval
        )
    }

    /// Manually trigger update check (Sparkle handles all UI)
    @objc func checkForUpdatesWithFeedback() {
        guard PHTVBuildInfo.updatesEnabled else {
            NSLog("[Sparkle] Manual check ignored because updates are disabled for Debug build")
            return
        }

        NSLog("[Sparkle] Manual check requested")
        configureAutomaticInstallPreferences(on: updater)
        updater.checkForUpdates()
    }

    /// Background update check
    @objc func checkForUpdates() {
        guard PHTVBuildInfo.updatesEnabled else {
            NSLog("[Sparkle] Background check ignored because updates are disabled for Debug build")
            return
        }

        NSLog("[Sparkle] Background check requested")
        configureAutomaticInstallPreferences(on: updater)
        guard updater.automaticallyChecksForUpdates else {
            NSLog("[Sparkle] Skipping background check because automatic checks are disabled")
            return
        }
        updater.checkForUpdatesInBackground()
    }

    /// PHTV looks for an update whenever it starts. Sparkle has just done so
    /// when a check was due; another one would show the same window again
    /// right after "Remind Me Later".
    func checkForUpdatesAfterLaunch() {
        guard PHTVBuildInfo.updatesEnabled else { return }
        if let lastCheck = updater.lastUpdateCheckDate, abs(lastCheck.timeIntervalSinceNow) < 60 { return }
        checkForUpdates()
    }

    /// Called when this login session returns to the console. Update checks
    /// are blocked while off-console (issue #196); if a scheduled check came
    /// due during that window, run it now instead of waiting a full interval.
    @objc func resumeUpdateChecksAfterSessionBecameActive() {
        guard PHTVBuildInfo.updatesEnabled else { return }
        configureAutomaticInstallPreferences(on: updater)
        guard updater.automaticallyChecksForUpdates else { return }

        let lastCheck = updater.lastUpdateCheckDate ?? .distantPast
        guard Date().timeIntervalSince(lastCheck) >= updater.updateCheckInterval else { return }

        NSLog("[Sparkle] Session became active with an overdue check - checking in background")
        updater.checkForUpdatesInBackground()
    }

    /// Configure update check interval in seconds
    @objc func setUpdateCheckInterval(_ interval: TimeInterval) {
        guard PHTVBuildInfo.updatesEnabled else {
            NSLog("[Sparkle] Update interval change ignored because updates are disabled for Debug build")
            return
        }

        NSLog("[Sparkle] Update interval set to %.0f seconds", interval)
        updater.updateCheckInterval = interval
    }

    private func configureAutomaticInstallPreferences(on updater: SPUUpdater) {
        let defaults = UserDefaults.standard
        defaults.enforceStableUpdateChannel()
        
        let interval = defaults.integer(forKey: UserDefaultsKey.updateCheckInterval, default: Defaults.updateCheckInterval)
        let autoChecks = interval != 0
        let autoInstall = defaults.bool(
            forKey: UserDefaultsKey.autoInstallUpdates,
            default: Defaults.autoInstallUpdates
        )
        
        updater.automaticallyChecksForUpdates = autoChecks
        updater.automaticallyDownloadsUpdates = autoInstall
        
        if autoChecks {
            updater.updateCheckInterval = TimeInterval(interval)
        }
    }
}

private final class SparkleUpdaterDelegate: NSObject, SPUUpdaterDelegate {
    /// With fast user switching, PHTV runs once per logged-in account. Only
    /// the on-console instance may perform update activity: an off-console
    /// instance replacing /Applications/PHTV.app underneath the instance the
    /// active user is running freezes both sessions (issue #196).
    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard PHTVSessionConsoleService.shouldAllowUpdateActivity() else {
            NSLog("[Sparkle] Blocking update check: session is not on console")
            throw NSError(
                domain: "com.phamhungtien.phtv.sparkle",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Session is not on console; update deferred."]
            )
        }
    }

    func updater(_ updater: SPUUpdater, willInstallUpdate item: SUAppcastItem) {
        NSLog("[Sparkle] Will install update: %@", item.displayVersionString)
    }

    /// PHTV comes back by itself after an update, usually while the person
    /// types somewhere else. Only someone looking at its window gets it back.
    func updaterWillRelaunchApplication(_ updater: SPUUpdater) {
        PHTVRestartNote.leave(showsSettings: NSApp.isActive && SettingsWindowHelper.isOpen)
    }

    func updater(_ updater: SPUUpdater,
                 willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        guard UserDefaults.standard.bool(
            forKey: UserDefaultsKey.autoInstallUpdates,
            default: Defaults.autoInstallUpdates
        ) else {
            return false
        }

        // Never swap the app bundle from a background session; leave the
        // update staged so Sparkle installs it on quit/relaunch instead.
        guard PHTVSessionConsoleService.shouldAllowUpdateActivity() else {
            NSLog("[Sparkle] Deferring immediate install of %@: session is not on console", item.displayVersionString)
            return false
        }

        NSLog("[Sparkle] Auto-install update on quit requested for %@ - installing immediately", item.displayVersionString)
        immediateInstallHandler()
        return true
    }

    func feedURLString(for updater: SPUUpdater) -> String? {
        // Route to arch-specific appcast so users only download the binary for their CPU.
        // Legacy universal builds (pre-2.6.7) don't have this delegate, so they fall back to
        // the hardcoded SUFeedURL (appcast.xml = arm64 feed) in Info.plist.
        var size = 0
        sysctlbyname("hw.optional.arm64", nil, &size, nil, 0)
        var isArm64: Int32 = 0
        sysctlbyname("hw.optional.arm64", &isArm64, &size, nil, 0)

        let feed = isArm64 != 0
            ? "https://phamhungtien.github.io/PHTV/appcast.xml"
            : "https://phamhungtien.github.io/PHTV/appcast-intel.xml"
        NSLog("[Sparkle] Using feed: %@", feed)
        return feed
    }
}

@MainActor
private final class SparkleUserDriverDelegate: NSObject, SPUStandardUserDriverDelegate {
    private final class TrackedWindow {
        weak var window: NSWindow?
        let originalLevel: NSWindow.Level

        init(window: NSWindow, originalLevel: NSWindow.Level) {
            self.window = window
            self.originalLevel = originalLevel
        }
    }

    private var trackedWindows: [TrackedWindow] = []
    private var isUpdateSessionActive = false
    private var observerTasks: [Task<Void, Never>] = []
    private var cascadeScanTasks: [Task<Void, Never>] = []
    /// Cascade scan delays (seconds) after session begins, to catch windows that appear slightly late
    private static let scanDelays: [TimeInterval] = [0.05, 0.15, 0.35, 0.7, 1.2, 2.0, 3.5]

    override init() {
        super.init()
        registerObservers()
    }

    deinit {
        observerTasks.forEach { $0.cancel() }
        cascadeScanTasks.forEach { $0.cancel() }
    }

    nonisolated var supportsGentleScheduledUpdateReminders: Bool {
        true
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool,
                                                               forUpdate update: SUAppcastItem,
                                                               state: SPUUserUpdateState) {
        _ = handleShowingUpdate
        _ = update
        _ = state
        Task { @MainActor [weak self] in
            self?.beginUpdateSession()
        }
    }

    nonisolated func standardUserDriverWillShowModalAlert() {
        Task { @MainActor [weak self] in
            self?.beginUpdateSession()
        }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            UserDefaults.standard.enforceStableUpdateChannel()
            self.isUpdateSessionActive = false
            self.cancelCascadeScans()
            self.restoreWindowLevels()
        }
    }

    private func registerObservers() {
        observerTasks.forEach { $0.cancel() }
        observerTasks = [
            makeObserverTask(name: NSWindow.didBecomeMainNotification) { [weak self] notification in
                self?.handleWindowBecameKey(notification)
            },
            makeObserverTask(name: NSWindow.didBecomeKeyNotification) { [weak self] notification in
                self?.handleWindowBecameKey(notification)
            },
            makeObserverTask(name: NSApplication.didBecomeActiveNotification) { [weak self] notification in
                self?.handleAppDidBecomeActive(notification)
            }
        ]
    }

    @objc
    private func handleWindowBecameKey(_ notification: Notification) {
        guard isUpdateSessionActive,
              let window = notification.object as? NSWindow,
              isSparkleWindow(window) else { return }
        promoteWindow(window)
    }

    @objc
    private func handleAppDidBecomeActive(_ notification: Notification) {
        _ = notification
        guard isUpdateSessionActive else { return }
        bringUpdatePopupToFront()
    }

    private func beginUpdateSession() {
        guard !isUpdateSessionActive else {
            // Already active — just re-scan in case a new window appeared.
            bringUpdatePopupToFront()
            return
        }
        isUpdateSessionActive = true
        NSApp.activate(ignoringOtherApps: true)
        bringUpdatePopupToFront()
        // Schedule cascade scans so windows that appear with a delay are still promoted.
        scheduleCascadeScans()
    }

    /// Fires `bringUpdatePopupToFront` at each delay offset so late-appearing Sparkle
    /// windows (e.g. the "No updates available" alert) are always pinned on top.
    private func scheduleCascadeScans() {
        cancelCascadeScans()
        cascadeScanTasks = Self.scanDelays.map { delay in
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard let self, !Task.isCancelled, self.isUpdateSessionActive else { return }
                self.bringUpdatePopupToFront()
            }
        }
    }

    /// PHTV itself only comes to the front for a window that was not there
    /// before: whoever has gone back to their work is left alone.
    private func bringUpdatePopupToFront() {
        let windows = NSApp.windows.filter { $0.isVisible && isSparkleWindow($0) }
        if windows.contains(where: { !isTracked($0) }) {
            NSApp.activate(ignoringOtherApps: true)
        }
        windows.forEach(promoteWindow)
        trackedWindows.removeAll { $0.window == nil }
    }

    private func isTracked(_ window: NSWindow) -> Bool {
        trackedWindows.contains { $0.window === window }
    }

    private func promoteWindow(_ window: NSWindow) {
        if !isTracked(window) {
            trackedWindows.append(TrackedWindow(window: window, originalLevel: window.level))
        }
        window.level = .floating
        window.collectionBehavior.insert(.fullScreenAuxiliary)
        window.orderFrontRegardless()
    }

    private func restoreWindowLevels() {
        for tracked in trackedWindows {
            guard let window = tracked.window else { continue }
            window.level = tracked.originalLevel
        }
        trackedWindows.removeAll()
    }

    private func makeObserverTask(
        name: Notification.Name,
        handler: @escaping @MainActor (Notification) -> Void
    ) -> Task<Void, Never> {
        Task { @MainActor in
            for await notification in NotificationCenter.default.notifications(named: name) {
                guard !Task.isCancelled else { break }
                handler(notification)
            }
        }
    }

    private func cancelCascadeScans() {
        cascadeScanTasks.forEach { $0.cancel() }
        cascadeScanTasks.removeAll()
    }

    /// Detects whether a window belongs to Sparkle by checking bundle IDs and class names.
    private func isSparkleWindow(_ window: NSWindow) -> Bool {
        let sparkleKeywords = ["sparkle", "spu", "suupdater"]

        func matchesSparkle(_ string: String) -> Bool {
            let lower = string.lowercased()
            return sparkleKeywords.contains(where: { lower.contains($0) })
        }

        if let controller = window.windowController {
            let cls = type(of: controller)
            if matchesSparkle(Bundle(for: cls).bundleIdentifier ?? "") { return true }
            if matchesSparkle(String(describing: cls)) { return true }
        }

        if let delegate = window.delegate {
            let cls = type(of: delegate)
            if matchesSparkle(Bundle(for: cls).bundleIdentifier ?? "") { return true }
            if matchesSparkle(String(describing: cls)) { return true }
        }

        if matchesSparkle(String(describing: type(of: window))) { return true }

        return false
    }
}
