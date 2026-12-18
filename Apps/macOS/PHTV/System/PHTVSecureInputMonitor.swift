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

/// What the menu shows while Secure Input is on.
struct PHTVSecureInputWarning: Equatable {
    var title: String
    var hint: String
    /// The likely holder to bring forward and back, when it is not in front.
    var switchTargetPID: pid_t?
    var switchTargetName: String?
    /// The holder the menu offers to quit: quitting it always releases the hold.
    var quitTargetPID: pid_t?
    var quitTargetName: String?
}

/// Pure bookkeeping, fed by the health check every couple of seconds.
struct PHTVSecureInputTracker {
    /// Typing a password takes a few seconds; a hold this long blocks typing.
    static let attentionDelay: TimeInterval = 20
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

    /// The menu bar icon shows a lock once a hold has lasted past a
    /// password's worth of typing, unless PHTV still sees the keys typed in
    /// the app in front.
    func needsAttention(at date: Date, frontmostPID: pid_t?) -> Bool {
        guard let hold, (heldDuration(at: date) ?? 0) >= Self.attentionDelay else { return false }
        if let frontmostPID, hold.passing[frontmostPID] != nil { return false }
        return true
    }

    func warning(at date: Date, frontmostPID: pid_t?, holderIsQuittable: Bool = true) -> PHTVSecureInputWarning? {
        guard let hold else { return nil }
        let held = heldDuration(at: date) ?? 0
        let suffix = held >= Self.attentionDelay ? " · \(Self.menuDuration(held))" : ""
        let frontPasses = frontmostPID.map { hold.passing[$0] != nil } ?? false
        // The registry names the real holder: that app, wherever it is, is the
        // one to quit. Several blocked apps mean the block is system-wide.
        if let holder = hold.reportedName, let holderPID = hold.reportedPID, !frontPasses {
            let inFront = holderPID == frontmostPID
            let everywhere = hold.blocked.count >= 2 || !inFront
            let quit = holderIsQuittable && held >= Self.attentionDelay
            var warning = PHTVSecureInputWarning(
                title: L("%@ đang chặn bộ gõ%@", "\(holder)", "\(suffix)"),
                hint: everywhere
                    ? L("%@%@ giữ Nhập liệu bảo mật nên mọi ứng dụng đều không gõ được tiếng Việt. Thoát hẳn %@ (⌘Q) để gõ lại.", "\(holder)", inFront ? "" : L(" (chạy nền)"), "\(holder)")
                    : L("Thường do ô mật khẩu trong %@. Rời ô đó mà vẫn vậy thì thoát hẳn %@ (⌘Q) rồi mở lại.", "\(holder)", "\(holder)"))
            if quit {
                warning.quitTargetPID = holderPID
                warning.quitTargetName = holder
            }
            if !inFront {
                warning.switchTargetPID = holderPID
                warning.switchTargetName = holder
            }
            return warning
        }
        if let pid = frontmostPID, let name = hold.blocked[pid] {
            return PHTVSecureInputWarning(
                title: L("%@ đang chặn bộ gõ%@", "\(name)", "\(suffix)"),
                hint: L("%@ giữ Nhập liệu bảo mật nên phím gõ trong đó không tới được PHTV. Thoát hẳn %@ (⌘Q) rồi mở lại.", "\(name)", "\(name)"))
        }
        if let pid = frontmostPID, hold.passing[pid] != nil {
            if let holder = hold.reportedName, hold.reportedPID != pid {
                return PHTVSecureInputWarning(
                    title: L("%@ đang giữ Nhập liệu bảo mật%@", "\(holder)", "\(suffix)"),
                    hint: L("Ở đây vẫn gõ được. Ứng dụng nào không gõ được tiếng Việt thì thoát hẳn %@ (⌘Q).", "\(holder)"))
            }
            if let blocked = hold.blocked.values.sorted().first {
                return PHTVSecureInputWarning(
                    title: L("%@ đang chặn bộ gõ%@", "\(blocked)", "\(suffix)"),
                    hint: L("Ở đây vẫn gõ được. Trong %@ thì không: thoát hẳn %@ (⌘Q) rồi mở lại.", "\(blocked)", "\(blocked)"))
            }
            return PHTVSecureInputWarning(
                title: L("Nhập liệu bảo mật đang bật%@", "\(suffix)"),
                hint: L("Ở đây vẫn gõ được. App nào không gõ được tiếng Việt thì thoát hẳn app đó rồi mở lại."))
        }
        if let blocked = hold.blocked.values.sorted().first {
            return PHTVSecureInputWarning(
                title: L("%@ đang chặn bộ gõ%@", "\(blocked)", "\(suffix)"),
                hint: L("Phím gõ trong %@ không tới được PHTV. Thoát hẳn %@ (⌘Q) rồi mở lại.", "\(blocked)", "\(blocked)"))
        }
        guard let name = hold.startName else {
            return PHTVSecureInputWarning(
                title: L("Nhập liệu bảo mật đang bật%@", "\(suffix)"),
                hint: L("Đóng ô mật khẩu đang mở, hoặc khoá rồi mở khoá màn hình."))
        }
        if hold.startPID == frontmostPID {
            return PHTVSecureInputWarning(
                title: L("%@ đang bật Nhập liệu bảo mật%@", "\(name)", "\(suffix)"),
                hint: L("Thường do ô mật khẩu hoặc Secure Keyboard Entry trong %@.", "\(name)"))
        }
        return PHTVSecureInputWarning(
            title: L("Có thể %@ đang giữ Nhập liệu bảo mật%@", "\(name)", "\(suffix)"),
            hint: L("Chưa được thì thoát hẳn %@, hoặc khoá rồi mở khoá màn hình.", "\(name)"),
            switchTargetPID: hold.startPID,
            switchTargetName: name)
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

    static func menuDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        if total < 60 { return L("%@ giây", "\(total)") }
        if total < 3600 { return L("%@ phút", "\(total / 60)") }
        let minutes = total % 3600 / 60
        return minutes == 0 ? L("%@ giờ", "\(total / 3600)") : L("%@ giờ %@ phút", "\(total / 3600)", "\(minutes)")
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

/// Samples Secure Input from the health check, logs each change in public
/// text and tells the menu bar when typing in the app in front is blocked.
@MainActor
final class PHTVSecureInputMonitor {
    static let shared = PHTVSecureInputMonitor()

    private var tracker = PHTVSecureInputTracker()
    private(set) var needsAttention = false
    private var didLogAttention = false
    private var lastSampleUptime: TimeInterval?
    private var lastTapMachTime: UInt64 = 0
    private var frontmostPID: pid_t?

    private init() {}

    func refresh(now: Date = Date()) {
        let status = PHTVSecureInputService.currentStatus()
        let front = NSWorkspace.shared.frontmostApplication
        frontmostPID = front?.processIdentifier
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

        let attention = tracker.needsAttention(at: now, frontmostPID: frontmostPID)
        if attention, !didLogAttention, let hold = tracker.hold {
            didLogAttention = true
            PHTVPublicLog.secureInput.notice(
                "[SecureInput] on for \(PHTVSecureInputTracker.logDuration(now.timeIntervalSince(hold.since)), privacy: .public), held by \(PHTVSecureInputTracker.describe(hold.reportedName, hold.reportedPID), privacy: .public); menu bar warning shown")
        } else if !attention {
            didLogAttention = false
        }
        guard attention != needsAttention else { return }
        needsAttention = attention
        NotificationCenter.default.post(name: NotificationName.secureInputAttentionChanged, object: nil)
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

    func warning(now: Date = Date()) -> PHTVSecureInputWarning? {
        tracker.warning(at: now, frontmostPID: frontmostPID, holderIsQuittable: holderIsQuittable)
    }

    /// An ordinary app the user can quit: not loginwindow (the lock screen
    /// or a login prompt) and not PHTV.
    private var holderIsQuittable: Bool {
        guard let pid = tracker.hold?.reportedPID, pid != getpid(),
              let app = NSRunningApplication(processIdentifier: pid),
              app.activationPolicy == .regular,
              app.bundleIdentifier != "com.apple.loginwindow" else { return false }
        return true
    }

    /// The status item's tooltip while the icon shows the lock.
    func toolTip(now: Date = Date()) -> String? {
        guard needsAttention, let warning = warning(now: now) else { return nil }
        return L("PHTV không thêm dấu được: %@. Mở menu PHTV để xem cách gõ lại.", "\(warning.title)")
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
