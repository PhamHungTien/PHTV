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
struct PHTVSecureInputHold: Equatable {
    var ownerPID: pid_t?
    var ownerName: String?
    /// When Secure Input was first seen on. A change of holder keeps it:
    /// typing has been blocked all along.
    var since: Date
    /// Whether the app macOS names was the frontmost app at the last sample.
    var isOwnerFrontmost: Bool
}

/// What the menu shows while Secure Input is on.
struct PHTVSecureInputWarning: Equatable {
    var title: String
    var hint: String
    /// The holder to bring forward and back, when it runs in the background.
    var switchTargetPID: pid_t?
    var switchTargetName: String?
}

/// Pure bookkeeping, fed by the health check every couple of seconds.
struct PHTVSecureInputTracker {
    /// Typing a password takes a few seconds; a hold this long blocks typing.
    static let attentionDelay: TimeInterval = 20
    static let historyLimit = 12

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
        at date: Date
    ) -> [String] {
        var changes: [String] = []
        guard status.isEnabled else {
            if let hold {
                changes.append(
                    "off after \(Self.logDuration(date.timeIntervalSince(hold.since))), last holder \(Self.describe(hold.ownerName, hold.ownerPID))")
                self.hold = nil
            }
            return record(changes, at: date)
        }

        let ownerIsFront = status.ownerPID != nil && status.ownerPID == frontmostPID
        let front = frontmostName ?? "unknown"
        let place: String
        if status.ownerPID == nil {
            place = "front: \(front)"
        } else {
            place = ownerIsFront ? "in front" : "in the background, front: \(front)"
        }
        if var current = hold {
            if current.ownerPID != status.ownerPID {
                current.ownerPID = status.ownerPID
                current.ownerName = status.ownerName
                current.isOwnerFrontmost = ownerIsFront
                changes.append("holder now \(Self.describe(status.ownerName, status.ownerPID)), \(place)")
            } else if current.isOwnerFrontmost != ownerIsFront {
                current.isOwnerFrontmost = ownerIsFront
                changes.append("\(Self.describe(status.ownerName, status.ownerPID)) \(ownerIsFront ? "came to the front" : "went to the background"), still holding")
            }
            hold = current
        } else {
            hold = PHTVSecureInputHold(
                ownerPID: status.ownerPID,
                ownerName: status.ownerName,
                since: date,
                isOwnerFrontmost: ownerIsFront)
            changes.append("on, holder \(Self.describe(status.ownerName, status.ownerPID)), \(place)")
        }
        return record(changes, at: date)
    }

    func heldDuration(at date: Date) -> TimeInterval? {
        hold.map { max(0, date.timeIntervalSince($0.since)) }
    }

    /// The menu bar icon changes once a hold has lasted past a password's worth of typing.
    func needsAttention(at date: Date) -> Bool {
        (heldDuration(at: date) ?? 0) >= Self.attentionDelay
    }

    func warning(at date: Date) -> PHTVSecureInputWarning? {
        guard let hold else { return nil }
        let held = heldDuration(at: date) ?? 0
        let suffix = held >= Self.attentionDelay ? " · \(Self.menuDuration(held))" : ""
        guard let name = hold.ownerName else {
            return PHTVSecureInputWarning(
                title: "macOS đang bật Nhập liệu bảo mật\(suffix)",
                hint: "Đóng ô mật khẩu đang mở, hoặc khoá rồi mở khoá màn hình.")
        }
        if hold.isOwnerFrontmost {
            return PHTVSecureInputWarning(
                title: "\(name) đang bật Nhập liệu bảo mật\(suffix)",
                hint: "Thường do ô mật khẩu hoặc Secure Keyboard Entry trong \(name).")
        }
        return PHTVSecureInputWarning(
            title: "\(name) (chạy nền) đang giữ Nhập liệu bảo mật\(suffix)",
            hint: "Chưa được thì thoát hẳn \(name), hoặc khoá rồi mở khoá màn hình.",
            switchTargetPID: hold.ownerPID,
            switchTargetName: name)
    }

    /// One line for bug reports.
    func reportDescription(at date: Date) -> String {
        guard let hold else { return "Off" }
        var text = "⚠️ On for \(Self.logDuration(heldDuration(at: date) ?? 0)) — \(Self.describe(hold.ownerName, hold.ownerPID))"
        if hold.ownerPID != nil {
            text += hold.isOwnerFrontmost ? ", in front" : ", in the background"
        }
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

    static func logDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        if total < 60 { return "\(total)s" }
        if total < 3600 { return "\(total / 60)m \(total % 60)s" }
        return "\(total / 3600)h \(total % 3600 / 60)m"
    }

    static func menuDuration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        if total < 60 { return "\(total) giây" }
        if total < 3600 { return "\(total / 60) phút" }
        let minutes = total % 3600 / 60
        return minutes == 0 ? "\(total / 3600) giờ" : "\(total / 3600) giờ \(minutes) phút"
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
/// text and tells the menu bar when a hold has gone on long enough to show.
@MainActor
final class PHTVSecureInputMonitor {
    static let shared = PHTVSecureInputMonitor()

    private var tracker = PHTVSecureInputTracker()
    private(set) var needsAttention = false
    private var didLogAttention = false

    private init() {}

    func refresh(now: Date = Date()) {
        let status = PHTVSecureInputService.currentStatus()
        let front = NSWorkspace.shared.frontmostApplication
        let changes = tracker.observe(
            status,
            frontmostPID: front?.processIdentifier,
            frontmostName: front?.localizedName,
            at: now)
        for change in changes {
            PHTVPublicLog.secureInput.notice("[SecureInput] \(change, privacy: .public)")
        }

        let attention = tracker.needsAttention(at: now)
        if attention, !didLogAttention, let hold = tracker.hold {
            didLogAttention = true
            PHTVPublicLog.secureInput.notice(
                "[SecureInput] on for \(PHTVSecureInputTracker.logDuration(now.timeIntervalSince(hold.since)), privacy: .public), typing is blocked in every app; menu bar warning shown")
        } else if !attention {
            didLogAttention = false
        }
        guard attention != needsAttention else { return }
        needsAttention = attention
        NotificationCenter.default.post(name: NotificationName.secureInputAttentionChanged, object: nil)
    }

    func warning(now: Date = Date()) -> PHTVSecureInputWarning? {
        tracker.warning(at: now)
    }

    /// The status item's tooltip while the icon shows the lock.
    func toolTip() -> String? {
        guard needsAttention, let hold = tracker.hold else { return nil }
        let holder = hold.ownerName.map { "\($0) đang giữ" } ?? "macOS đang bật"
        return "\(holder) Nhập liệu bảo mật nên PHTV không thêm dấu được. Mở menu PHTV để xem cách gõ lại."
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
