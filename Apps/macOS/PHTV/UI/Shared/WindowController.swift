//
//  WindowController.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI
import AppKit

/// Window controller for hosting SwiftUI views in NSWindow
class SwiftUIWindowController: NSWindowController, NSWindowDelegate {

    convenience init<Content: View>(
        rootView: Content,
        title: String,
        size: NSSize = NSSize(width: 800, height: 600),
        unifiedTitlebar: Bool = false,
        frameAutosaveName: String? = nil,
        redrawsOnLanguageChange: Bool = true
    ) {
        let styleMask: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable]

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: size.width, height: size.height),
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        
        window.title = L(key: title)
        // Views that keep state across a language change (Settings) redraw
        // themselves; rebuilding them from the root would reset that state.
        if redrawsOnLanguageChange {
            window.contentViewController = NSHostingController(rootView: rootView.phtvLanguageScoped())
        } else {
            window.contentViewController = NSHostingController(rootView: rootView)
        }

        let resolvedAutosaveName = frameAutosaveName ?? (!title.isEmpty ? title : nil)
        if let resolvedAutosaveName {
            if !window.setFrameUsingName(resolvedAutosaveName) {
                window.center()
            }
            window.setFrameAutosaveName(resolvedAutosaveName)
        } else {
            window.center()
        }
        
        if unifiedTitlebar {
            window.styleMask.insert(.fullSizeContentView)
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = false
            if #available(macOS 11.0, *) {
                // .unified aligns toolbar items with the titlebar traffic-light area,
                // matching the compact look used by System Settings.
                window.toolbarStyle = .unified
            }
        }

        self.init(window: window)
        window.delegate = self
        titleKey = title
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(interfaceLanguageDidChange),
            name: PHTVLanguageModel.didChangeNotification,
            object: nil
        )
    }

    /// Vietnamese window title, translated whenever the language changes.
    private var titleKey = ""

    @objc private func interfaceLanguageDidChange(_ notification: Notification) {
        guard let window else { return }
        // Leave titles that SwiftUI sets (such as the selected settings tab).
        let fixedTitles = PHTVInterfaceLanguage.allCases.map { PHTVLocalization.translate(titleKey, to: $0) }
        if fixedTitles.contains(window.title) {
            window.title = L(key: titleKey)
        }
    }
    
    func show() {
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    // Handle window close to release reference
    func windowWillClose(_ notification: Notification) {
        // Restore dock icon state to user preference when closing settings
        if window?.identifier?.rawValue.hasPrefix("settings") == true {
            Task { @MainActor in
                AppState.shared.flushPendingSettingsForWindowClose()
            }
            SettingsWindowHelper.releaseSettingsWindow()
            let appDelegate = AppDelegate.current()
            let showDock = AppState.shared.showIconOnDock
            appDelegate?.showIcon(showDock)
        }
    }

}

    // MARK: - Convenience Factory Methods
extension SwiftUIWindowController {
    
    static func settingsWindow() -> SwiftUIWindowController {
        let controller = SwiftUIWindowController(
            rootView: SettingsWindowContent()
                .environment(AppState.shared)
                .frame(
                    minWidth: SettingsLayout.windowMinSize.width,
                    idealWidth: SettingsLayout.windowIdealSize.width,
                    minHeight: SettingsLayout.windowMinSize.height,
                    idealHeight: SettingsLayout.windowIdealSize.height
                ),
            title: "Cài đặt PHTV",
            size: NSSize(
                width: SettingsLayout.windowIdealSize.width,
                height: SettingsLayout.windowIdealSize.height
            ),
            unifiedTitlebar: false,
            frameAutosaveName: "PHSettingsWindow",
            redrawsOnLanguageChange: false
        )
        // Set minimum window size to prevent sidebar from being too narrow
        controller.window?.identifier = NSUserInterfaceItemIdentifier("settings-window-controller")
        controller.window?.minSize = NSSize(
            width: SettingsLayout.windowMinSize.width,
            height: SettingsLayout.windowMinSize.height
        )
        return controller
    }
    
    static func aboutWindow() -> SwiftUIWindowController {
        let controller = SwiftUIWindowController(
            rootView: AboutView()
                .environment(AppState.shared),
            title: "Về PHTV",
            size: NSSize(width: 500, height: 600)
        )
        if let mask = controller.window?.styleMask {
            var newMask = mask
            newMask.remove(.resizable)
            controller.window?.styleMask = newMask
        }
        return controller
    }
}
