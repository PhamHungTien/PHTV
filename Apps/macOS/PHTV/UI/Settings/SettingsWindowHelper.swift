//
//  SettingsWindowHelper.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI
import AppKit

@MainActor
enum SettingsWindowHelper {
    static let windowID = "settings-main"

    /// SwiftUI makes the window the first time it opens and keeps it after
    /// that.
    static var window: NSWindow? {
        NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("settings") == true }
    }

    static var isOpen: Bool { window?.isVisible == true }

    static func openSettingsWindow() {
        if focusExistingSettingsWindow() {
            return
        }

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        openNativeSettingsWindow()
    }

    /// While PHTV launches, the menu that opens the window may not be there
    /// yet.
    static func openSettingsAfterLaunch() {
        Task { @MainActor in
            for _ in 0..<60 {
                openSettingsWindow()
                if isOpen { return }
                try? await Task.sleep(for: .milliseconds(50))
            }
            NSLog("[Settings] The window did not open after launch")
        }
    }

    /// macOS 14 always opens the first window of a SwiftUI app at launch.
    /// Later versions leave it closed, see `opensOnlyWhenAsked()`.
    static func closeWindowOpenedAtLaunch() {
        if #available(macOS 15.0, *) { return }
        window?.close()
    }

    private static func focusExistingSettingsWindow() -> Bool {
        guard let window else { return false }
        applyWindowConfiguration(to: window, alwaysOnTop: AppState.shared.settingsWindowAlwaysOnTop)

        // Ensure window is not minimized
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }

        // Bring window to front after its final state is restored.
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        return true
    }

    private static func openNativeSettingsWindow() {
        guard let appMenu = NSApp.mainMenu?.items.first?.submenu,
              let index = appMenu.items.firstIndex(where: { $0.keyEquivalent == "," }) else { return }
        appMenu.performActionForItem(at: index)
    }

    static func applyWindowConfiguration(to window: NSWindow, alwaysOnTop: Bool) {
        let level: NSWindow.Level = alwaysOnTop ? .floating : .normal
        if window.level != level { window.level = level }
        if window.hidesOnDeactivate { window.hidesOnDeactivate = false }
    }

    static func releaseSettingsWindow() {
    }
}

extension Scene {
    /// SwiftUI opens the first window of an app whenever the app starts, also
    /// when an update starts it again.
    func opensOnlyWhenAsked() -> some Scene {
        if #available(macOS 15.0, *) {
            return defaultLaunchBehavior(.suppressed)
        } else {
            return self
        }
    }
}
