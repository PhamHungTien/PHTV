//
//  PHTVApp.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import SwiftUI

@main
struct PHTVApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        PHTVTestHostEnvironment.prepareIfNeeded()
        NSLog("PHTV-APP-INIT-START")

        // Configure memory-only URL cache before any service can create URL sessions.
        // This avoids fallback disk cache paths that may fail in sandboxed contexts.
        URLCache.shared = URLCache(
            memoryCapacity: 8 * 1024 * 1024,
            diskCapacity: 0,
            diskPath: nil
        )

        if phtvIsRunningUnderXCTest() {
            NSLog("PHTV-APP-INIT-XCTEST-SKIP")
            return
        }

        // Keep people who used PHTV before it followed the macOS language on
        // the language they already saw, then pick the language to draw in.
        let defaults = UserDefaults.standard
        PHTVLocalization.migrateIfNeeded(
            isExistingInstall: defaults.object(forKey: "NonFirstTime") != nil
                || defaults.bool(forKey: UserDefaultsKey.onboardingCompleted)
        )
        PHTVLocalization.refresh()

        // CRITICAL: Initialize AppState first so all shared state is ready
        // before any notification-driven services start.
        do {
            try SettingsBackupService().recoverInterruptedImport()
        } catch {
            SettingsBackupService.stopToProtectData(after: error)
        }
        PHTVTemporarySettings.restoreOwnValues()
        _ = AppState.shared
        MemoryPressureMonitor.shared.start()

        // Initialize SettingsNotificationObserver to listen for notifications
        _ = SettingsNotificationObserver.shared
        NSLog("PHTV-APP-INIT-END")
    }

    var body: some Scene {
        // Reading the language rebuilds the window title and commands when it changes.
        let _ = PHTVLanguageModel.shared.language
        // Menu bar icon and menu are managed by StatusBarMenuManager (NSStatusItem + NSMenu).
        // This gives native submenu hover behavior that SwiftUI MenuBarExtra lacks.
        Window(L("Cài đặt PHTV"), id: SettingsWindowHelper.windowID) {
            SettingsWindowContent()
                .environment(AppState.shared)
        }
        .defaultSize(width: SettingsLayout.windowIdealSize.width, height: SettingsLayout.windowIdealSize.height)
        .opensOnlyWhenAsked()
        .commands {
            PHTVCommands()
        }


    }
}
