//
//  PHTVSecureInputMonitor.swift
//  PHTV
//
//  Follows Secure Event Input over time: who macOS says holds it, for how
//  long, and whether that app is even in front.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation
import OSLog

/// Unified-log channels whose text is public, so `log show` and bug reports
/// keep the evidence. Only facts about apps and PHTV's own state go here,
/// never anything the user typed.
enum PHTVPublicLog {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.phamhungtien.phtv"
    static let secureInput = Logger(subsystem: subsystem, category: "SecureInput")
    static let runtime = Logger(subsystem: subsystem, category: "Runtime")
}

/// One unbroken stretch of Secure Event Input, as the health check saw it.
///
/// The holder comes from the I/O Registry's console user entry (the session
/// dictionary follows the frontmost app on macOS 27). For each app the user
/// types in, the tracker also records whether keys still reach PHTV's tap,
/// which shows where typing is really blocked (issues #242, #246).
struct PHTVSecureInputHold: Equatable {
    var since: Date
    /// The app in front when Secure Input came on: the likeliest holder.
    var startPID: pid_t?
    var startName: String?
    /// What macOS reports as the holder at the last sample.
    var reportedPID: pid_t?
    var reportedName: String?
    /// Apps whose keys reached PHTV during this hold.
    var passing: [pid_t: String] = [:]
    /// Apps whose keys did not reach PHTV during this hold.
    var blocked: [pid_t: String] = [:]
    var missStreakPID: pid_t?
    var missStreak = 0
}

/// Whether the user typed since the last sample, and whether PHTV saw it.
enum PHTVKeyEvidence: Equatable {
    case reachedTap
    case missedTap
}

/// Pure bookkeeping, fed by the health check every couple of seconds.
struct PHTVSecureInputTracker {
    /// Samples in a row with typed keys that never reached the tap.
    static let blockedAfterMisses = 2
    static let historyLimit = 16

    struct Event: Equatable {
        let date: Date
        let text: String
    }

    private(set) var hold: PHTVSecureInputHold?
    private(set) var history: [Event] = []

    /// Records one sample. Returns the changes it saw, already worded for the log.
    mutating func observe(
        _ status: PHTVSecureInputService.Status,
        frontmostPID: pid_t?,
        frontmostName: String?,
        keys: PHTVKeyEvidence? = nil,
        at date: Date
    ) -> [String] {
        var changes: [String] = []
        guard status.isEnabled else {
            if let hold {
                var text = "off after \(Self.logDuration(date.timeIntervalSince(hold.since)))"
                if !hold.blocked.isEmpty {
                    text += "; keys were blocked in \(Self.names(hold.blocked))"
                }
                changes.append(text)
                self.hold = nil
            }
            return record(changes, at: date)
        }

        var current = hold ?? PHTVSecureInputHold(
            since: date,
            startPID: frontmostPID,
            startName: frontmostName,
            reportedPID: status.ownerPID,
            reportedName: status.ownerName)
        if hold == nil {
            changes.append(
                "on, held by \(Self.describe(status.ownerName, status.ownerPID)), front: \(Self.describe(frontmostName, frontmostPID))")
        } else if current.reportedPID != status.ownerPID {
            changes.append("held by \(Self.describe(status.ownerName, status.ownerPID)) now")
        }
        current.reportedPID = status.ownerPID
        current.reportedName = status.ownerName

        if let pid = frontmostPID, let keys {
            let name = frontmostName ?? "pid \(pid)"
            switch keys {
            case .reachedTap:
                current.missStreak = 0
                current.missStreakPID = nil
                if current.blocked.removeValue(forKey: pid) != nil {
                    changes.append("keys reach PHTV again in \(Self.describe(name, pid))")
                } else if current.passing[pid] == nil {
                    changes.append("keys still reach PHTV in \(Self.describe(name, pid))")
                }
                current.passing[pid] = name
            case .missedTap:
                current.missStreak = current.missStreakPID == pid ? current.missStreak + 1 : 1
                current.missStreakPID = pid
                if current.missStreak >= Self.blockedAfterMisses, current.blocked[pid] == nil {
                    current.blocked[pid] = name
                    current.passing.removeValue(forKey: pid)
                    changes.append("keys typed in \(Self.describe(name, pid)) do not reach PHTV")
                }
            }
        }
        hold = current
        return record(changes, at: date)
    }

    func heldDuration(at date: Date) -> TimeInterval? {
        hold.map { max(0, date.timeIntervalSince($0.since)) }
    }

    /// One line for bug reports.
    func reportDescription(at date: Date) -> String {
        guard let hold else { return "Off" }
        var text = "⚠️ On for \(Self.logDuration(heldDuration(at: date) ?? 0)), held by \(Self.describe(hold.reportedName, hold.reportedPID)), started with \(Self.describe(hold.startName, hold.startPID)) in front"
        if !hold.blocked.isEmpty { text += "; keys blocked in \(Self.names(hold.blocked))" }
        if !hold.passing.isEmpty { text += "; keys reach PHTV in \(Self.names(hold.passing))" }
        return text
    }

    static func describe(_ name: String?, _ pid: pid_t?) -> String {
        switch (name, pid) {
        case let (name?, pid?): return "\(name) (pid \(pid))"
        case let (name?, nil): return name
        case let (nil, pid?): return "pid \(pid)"
        case (nil, nil): return "unknown"
        }
    }

    private static func names(_ apps: [pid_t: String]) -> String {
        apps.sorted { $0.value < $1.value }.map { describe($0.value, $0.key) }.joined(separator: ", ")
    }

    static func logDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        if total < 60 { return "\(total)s" }
        if total < 3600 { return "\(total / 60)m \(total % 60)s" }
        return "\(total / 3600)h \(total % 3600 / 60)m"
    }

    private mutating func record(_ changes: [String], at date: Date) -> [String] {
        for change in changes {
            history.append(Event(date: date, text: change))
        }
        if history.count > Self.historyLimit {
            history.removeFirst(history.count - Self.historyLimit)
        }
        return changes
    }
}

/// Samples Secure Input from the health check and logs each change in public
/// text, so a bug report shows who held it and where typing was blocked.
@MainActor
final class PHTVSecureInputMonitor {
    static let shared = PHTVSecureInputMonitor()

    private var tracker = PHTVSecureInputTracker()
    private var lastSampleUptime: TimeInterval?
    private var lastTapMachTime: UInt64 = 0

    private init() {}

    func refresh(now: Date = Date()) {
        let status = PHTVSecureInputService.currentStatus()
        let front = NSWorkspace.shared.frontmostApplication
        let keys = sampleKeys()
        let changes = tracker.observe(
            status,
            frontmostPID: front?.processIdentifier,
            frontmostName: front?.localizedName,
            keys: status.isEnabled ? keys : nil,
            at: now)
        for change in changes {
            PHTVPublicLog.secureInput.notice("[SecureInput] \(change, privacy: .public)")
        }
    }

    /// Compares the tap's latest keyDown with the HID system's: a physical
    /// key pressed since the last sample that the tap never saw was withheld.
    private func sampleKeys() -> PHTVKeyEvidence? {
        let uptime = ProcessInfo.processInfo.systemUptime
        let previousUptime = lastSampleUptime
        lastSampleUptime = uptime
        let tapMachTime = PHTVEventTapWatchdogService.lastMainTapMachTime
        defer { lastTapMachTime = tapMachTime }
        guard let previousUptime else { return nil }
        if tapMachTime > lastTapMachTime { return .reachedTap }
        let sinceLastKey = CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown)
        return sinceLastKey < max(0.5, uptime - previousUptime) ? .missedTap : nil
    }

    func reportDescription(now: Date = Date()) -> String {
        tracker.reportDescription(at: now)
    }

    /// The recent changes, oldest first, for bug reports.
    func historyLines(limit: Int = PHTVSecureInputTracker.historyLimit) -> [String] {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm:ss"
        return tracker.history.suffix(limit).map { "[\(formatter.string(from: $0.date))] \($0.text)" }
    }
}
