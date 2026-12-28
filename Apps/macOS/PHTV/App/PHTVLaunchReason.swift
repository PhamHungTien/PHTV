//
//  PHTVLaunchReason.swift
//  PHTV
//
//  Why PHTV is starting, and whether its window belongs on the screen.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation

/// PHTV works from the menu bar. Its window is for whoever opens the app, not
/// for an update or a login that starts it.
enum PHTVLaunchReason: Equatable, Sendable {
    /// Someone opened it in Finder, Spotlight, Launchpad…
    case person
    /// macOS opened it at login.
    case login
    /// It had quit in order to start again.
    case restart(showsSettings: Bool)

    var showsSettings: Bool {
        switch self {
        case .person: true
        case .login: false
        case .restart(let showsSettings): showsSettings
        }
    }

    static func resolve(
        note: PHTVRestartNote?,
        isOpenedAtLogin: Bool,
        hasUpdatedItself: Bool,
        now: Date = Date()
    ) -> Self {
        if let note, note.isFresh(at: now) { return .restart(showsSettings: note.showsSettings) }
        if isOpenedAtLogin { return .login }
        return hasUpdatedItself ? .restart(showsSettings: false) : .person
    }

    /// Only right while the app finishes launching: the event that opened it
    /// is gone after that.
    @MainActor
    static func current(defaults: UserDefaults = .standard) -> Self {
        resolve(
            note: PHTVRestartNote.take(from: defaults),
            isOpenedAtLogin: isLoginEvent(NSAppleEventManager.shared().currentAppleEvent) || hasJustLoggedIn(at: loginDate),
            hasUpdatedItself: hasUpdatedItself(
                isFirstLaunchAfterUpdate: PHTVUpdateMaintenanceService.isFirstLaunchAfterUpdate,
                lastUpdateCheck: defaults.object(forKey: "SULastCheckTime") as? Date))
    }

    /// PHTV 3.7.24 and older left no note when they updated themselves. Only
    /// Sparkle's own time says so: it is set right before Sparkle installs an
    /// update, and hours old when someone installs one by hand.
    static func hasUpdatedItself(isFirstLaunchAfterUpdate: Bool, lastUpdateCheck: Date?, now: Date = Date()) -> Bool {
        guard isFirstLaunchAfterUpdate, let lastUpdateCheck else { return false }
        return (0...PHTVRestartNote.lifetime).contains(now.timeIntervalSince(lastUpdateCheck))
    }

    static func isLoginEvent(_ event: NSAppleEventDescriptor?) -> Bool {
        event?.eventID == kAEOpenApplication
            && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    /// With "Reopen windows when logging back in" macOS also opens the apps
    /// that were in the Dock before, and does not mark them as login items.
    static func hasJustLoggedIn(at login: Date?, now: Date = Date()) -> Bool {
        login.map { (0...60).contains(now.timeIntervalSince($0)) } ?? false
    }

    /// When this user last logged in at the Mac itself, as `who` shows it.
    private static var loginDate: Date? {
        func text<Field>(_ field: Field) -> String {
            withUnsafeBytes(of: field) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        }
        var latest: Date?
        setutxent()
        defer { endutxent() }
        while let entry = getutxent()?.pointee {
            guard Int32(entry.ut_type) == USER_PROCESS, text(entry.ut_line) == "console",
                  text(entry.ut_user) == NSUserName() else { continue }
            latest = Date(timeIntervalSince1970: TimeInterval(entry.ut_tv.tv_sec))
        }
        return latest
    }
}

/// Written when PHTV quits in order to start again, for the next launch to
/// find.
struct PHTVRestartNote: Equatable, Sendable {
    var date: Date
    var showsSettings: Bool

    static let defaultsKey = "RestartNote"
    /// Installing an update takes seconds. An older note belongs to a restart
    /// that never happened.
    static let lifetime: TimeInterval = 600

    func isFresh(at now: Date) -> Bool {
        (0...Self.lifetime).contains(now.timeIntervalSince(date))
    }

    static func leave(showsSettings: Bool, in defaults: UserDefaults = .standard, now: Date = Date()) {
        defaults.set(["date": now, "showsSettings": showsSettings] as [String: Any], forKey: defaultsKey)
    }

    static func take(from defaults: UserDefaults) -> Self? {
        guard let note = defaults.dictionary(forKey: defaultsKey) else { return nil }
        defaults.removeObject(forKey: defaultsKey)
        guard let date = note["date"] as? Date else { return nil }
        return Self(date: date, showsSettings: note["showsSettings"] as? Bool ?? false)
    }
}
