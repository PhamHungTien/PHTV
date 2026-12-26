//
//  PHTVSystemSettingsWindowTracker.swift
//  PHTV
//
//  Follows where someone is in System Settings by its windows alone.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import CoreGraphics

/// Where the person is in the System Settings pane.
enum PHTVSystemSettingsStage: String, Equatable, Sendable {
    /// No System Settings window on screen.
    case closed
    /// The list of apps, nothing open on top of it.
    case list
    /// The + menu.
    case addMenu
    /// The window to choose an app from the disk. The + button opens it right
    /// away when no app asked for the permission in the last minutes.
    case appPicker
    /// "Choose Apps for “PHTV” to Control", with its two buttons.
    case chooseAccess
    /// The red warning with one OK per item.
    case review
    /// Touch ID or the password.
    case authentication
    /// Some other window on top of the list.
    case other
}

/// macOS lets every app see the position and size of the windows on screen
/// (never their titles or content, which take a permission of their own).
/// That is enough to tell the steps apart, because each one opens a window of
/// its own shape.
struct PHTVSystemSettingsWindowTracker {
    struct Window: Equatable, Sendable {
        var ownerPID: pid_t
        var layer: Int
        /// Top-left origin, as Core Graphics reports it.
        var bounds: CGRect
    }

    struct Snapshot: Equatable, Sendable {
        var stage: PHTVSystemSettingsStage
        /// The main window, top-left origin. Nil when it is not on screen.
        var settingsBounds: CGRect?
        /// Open, but minimized, hidden or in another Space.
        var isOutOfSight = false

        static let closed = Self(stage: .closed, settingsBounds: nil)
    }

    static let settingsBundleIdentifier = "com.apple.systempreferences"

    @MainActor
    static func current() -> Snapshot {
        let settingsPIDs = Set(
            NSRunningApplication
                .runningApplications(withBundleIdentifier: settingsBundleIdentifier)
                .map(\.processIdentifier)
        )
        guard !settingsPIDs.isEmpty else { return .closed }
        // The sheets belong to background services of macOS. Whatever another
        // app shows on top of System Settings is none of the steps.
        let otherApps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .map(\.processIdentifier)
        let ignoredPIDs = Set(otherApps)
            .subtracting(settingsPIDs)
            .union([ProcessInfo.processInfo.processIdentifier])

        var snapshot = resolve(
            windows: windows(.optionOnScreenOnly),
            settingsPIDs: settingsPIDs,
            ignoredPIDs: ignoredPIDs
        )
        if snapshot.stage == .closed {
            snapshot.isOutOfSight = mainWindowIndex(in: windows(.optionAll), settingsPIDs: settingsPIDs) != nil
        }
        return snapshot
    }

    /// `windows` runs front to back, the order the window server lists them in.
    static func resolve(windows: [Window], settingsPIDs: Set<pid_t>, ignoredPIDs: Set<pid_t>) -> Snapshot {
        guard let mainIndex = mainWindowIndex(in: windows, settingsPIDs: settingsPIDs) else { return .closed }

        let main = windows[mainIndex].bounds
        // People may drag this one anywhere, so where it is says nothing.
        if windows[..<mainIndex].contains(where: { settingsPIDs.contains($0.ownerPID) && isAppPicker($0) }) {
            return Snapshot(stage: .appPicker, settingsBounds: main)
        }
        let onTop = windows[..<mainIndex].filter { window in
            !ignoredPIDs.contains(window.ownerPID)
                && window.bounds.width >= 80
                && window.bounds.height >= 40
                && main.insetBy(dx: -40, dy: -40).contains(CGPoint(x: window.bounds.midX, y: window.bounds.midY))
        }
        return Snapshot(stage: stage(of: onTop, main: main), settingsBounds: main)
    }

    private static func mainWindowIndex(in windows: [Window], settingsPIDs: Set<pid_t>) -> Int? {
        windows.indices
            .filter { index in
                let window = windows[index]
                return settingsPIDs.contains(window.ownerPID)
                    && window.layer == 0
                    && window.bounds.width >= 600
                    && window.bounds.height >= 300
            }
            .max { windows[$0].bounds.area < windows[$1].bounds.area }
    }

    private static func stage(of windows: [Window], main: CGRect) -> PHTVSystemSettingsStage {
        // macOS centres its sheets on the window, which tells them apart from
        // whatever else happens to be in front.
        let sheets = windows.filter { !isMenu($0) && abs($0.bounds.midX - main.midX) <= 12 }
        // They stay open behind each other: Touch ID sits on the warning, so
        // the smallest one decides.
        if sheets.contains(where: { (200...330).contains($0.bounds.width) && $0.bounds.height >= 180 }) {
            return .authentication
        }
        if let sheet = sheets.first(where: { (440...640).contains($0.bounds.width) && $0.bounds.height >= 200 }) {
            return sheet.bounds.height >= 480 ? .review : .chooseAccess
        }
        if windows.contains(where: isMenu) { return .addMenu }
        return sheets.isEmpty ? .list : .other
    }

    /// An open panel; the small alerts of System Settings share its layer.
    private static func isAppPicker(_ window: Window) -> Bool {
        window.layer == Int(CGWindowLevelForKey(.modalPanelWindow))
            && window.bounds.width >= 480
            && window.bounds.height >= 260
    }

    private static func isMenu(_ window: Window) -> Bool {
        window.layer == Int(CGWindowLevelForKey(.popUpMenuWindow))
    }

    private static func windows(_ option: CGWindowListOption) -> [Window] {
        let list = CGWindowListCopyWindowInfo([option, .excludeDesktopElements], kCGNullWindowID)
        return (list as? [[String: Any]] ?? []).compactMap { info in
            guard let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                  let layer = info[kCGWindowLayer as String] as? Int,
                  let dictionary = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dictionary) else {
                return nil
            }
            return Window(ownerPID: pid, layer: layer, bounds: bounds)
        }
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
}
