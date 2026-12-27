//
//  PHTVSecureInputService.swift
//  PHTV
//
//  Reports which process holds macOS Secure Event Input.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Carbon
import Foundation
import IOKit

/// While any process keeps Secure Event Input on, macOS withholds keystrokes
/// from every event tap, so PHTV cannot type. Password fields turn it on
/// briefly; some apps leave it on (a Terminal with Secure Keyboard Entry, a
/// stuck password prompt, a browser that never released a password field).
/// Only the app that turned it on can turn it off again. PHTVStandInTypist has
/// macOS type meanwhile, PHTVSecureInputMonitor keeps the facts for bug reports.
enum PHTVSecureInputService {
    static var isEnabled: Bool { IsSecureEventInputEnabled() }

    struct Status: Equatable {
        let isEnabled: Bool
        let ownerPID: pid_t?
        let ownerName: String?

        static let disabled = Status(isEnabled: false, ownerPID: nil, ownerName: nil)

        var reportDescription: String {
            guard isEnabled else { return "Off" }
            let owner = ownerName ?? "Unknown"
            if let ownerPID {
                return "⚠️ On — \(owner) (pid \(ownerPID))"
            }
            return "⚠️ On — \(owner)"
        }
    }

    static func ownerPID(fromSessionDictionary dictionary: [String: Any]?) -> pid_t? {
        guard let value = dictionary?["kCGSSessionSecureInputPID"] as? NSNumber else {
            return nil
        }
        let pid = value.int32Value
        return pid > 0 ? pid : nil
    }

    /// The holder as the registry records it. On macOS 27 the session
    /// dictionary below names the frontmost app instead, while the console
    /// user entry in the I/O Registry (what `ioreg` shows) keeps the real
    /// holder, such as a browser left in the background (issue #246).
    static func ownerPID(fromConsoleUsers users: [[String: Any]]?, userID: uid_t) -> pid_t? {
        guard let users else { return nil }
        let mine = users.filter { ($0["kCGSSessionUserIDKey"] as? NSNumber)?.uint32Value == userID }
        let candidates = mine.isEmpty ? users : mine
        let onConsole = candidates.first { ($0["kCGSSessionOnConsoleKey"] as? Bool) == true } ?? candidates.first
        return ownerPID(fromSessionDictionary: onConsole)
    }

    private static func consoleUsers() -> [[String: Any]]? {
        let root = IORegistryGetRootEntry(kIOMainPortDefault)
        guard root != 0 else { return nil }
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, "IOConsoleUsers" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? [[String: Any]]
    }

    static func currentStatus() -> Status {
        guard isEnabled else {
            return .disabled
        }
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        let pid = ownerPID(fromConsoleUsers: consoleUsers(), userID: getuid())
            ?? ownerPID(fromSessionDictionary: session)
        let app = pid.flatMap { NSRunningApplication(processIdentifier: $0) }
        let name = app?.localizedName ?? pid.flatMap(processName(forPID:))
        return Status(isEnabled: true, ownerPID: pid, ownerName: name)
    }

    private static func processName(forPID pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 256)
        let length = proc_name(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        let bytes = buffer.prefix(Int(length)).map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// True when this user is at the Mac and the screen is not locked.
    static func isSessionInUse() -> Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else { return true }
        return isInUse(session: session)
    }

    static func isInUse(session: [String: Any]) -> Bool {
        (session[kCGSessionOnConsoleKey as String] as? Bool ?? true)
            && !(session["CGSSessionScreenIsLocked"] as? Bool ?? false)
    }

    /// True when the console session belongs to this user and is active.
    /// Fast user switching moves keystrokes to another session.
    static func isSessionOnConsole() -> Bool {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any] else {
            return true
        }
        if let onConsole = session[kCGSessionOnConsoleKey as String] as? Bool {
            return onConsole
        }
        return true
    }
}
