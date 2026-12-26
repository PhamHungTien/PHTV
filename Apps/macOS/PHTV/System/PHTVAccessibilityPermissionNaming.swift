//
//  PHTVAccessibilityPermissionNaming.swift
//  PHTV
//
//  User-facing name for the macOS privacy permission PHTV types with.
//

import Foundation

enum PHTVAccessibilityPermissionNaming {
    /// The name System Settings shows, in the language of the Mac.
    static var displayName: String {
        PHTVSystemSettingsLabels.current.permissionPane
    }

    /// macOS 27.3 asks which apps to control before granting this pane.
    static var asksWhichAppsToControl: Bool {
        asksWhichAppsToControl(operatingSystemVersion: ProcessInfo.processInfo.operatingSystemVersion)
    }

    static func asksWhichAppsToControl(operatingSystemVersion version: OperatingSystemVersion) -> Bool {
        version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 3)
    }
}
