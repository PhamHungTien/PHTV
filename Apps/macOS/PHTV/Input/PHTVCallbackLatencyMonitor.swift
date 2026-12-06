//
//  PHTVCallbackLatencyMonitor.swift
//  PHTV
//
//  Measures how long the keyboard tap callback holds each event.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import CoreGraphics
import Foundation
import os

/// macOS disables an event tap whose callback keeps events waiting too long
/// (kCGEventTapDisabledByTimeout). PHTV re-enables it at once, but the keys
/// typed in between reach the app without accents. Slow callbacks are the
/// cause, so record them where users and bug reports can see them.
enum PHTVCallbackLatencyMonitor {
    /// A keystroke held this long is noticeable and is on its way to a timeout.
    static let slowThresholdMs: UInt64 = 150
    private static let logIntervalSeconds: TimeInterval = 30

    struct Snapshot: Equatable {
        var slowCount: UInt = 0
        var maxMs: UInt64 = 0
        var lastSlowMs: UInt64 = 0
        var lastSlowAt: Date?
        var lastSlowType: Int64 = 0
        var lastLoggedAt: Date?

        var reportDescription: String {
            guard slowCount > 0 else { return "no slow events" }
            var text = "\(slowCount) over \(PHTVCallbackLatencyMonitor.slowThresholdMs) ms, max \(maxMs) ms"
            if let lastSlowAt {
                let formatter = DateFormatter()
                formatter.dateFormat = "MM-dd HH:mm:ss"
                text += ", last \(lastSlowMs) ms at \(formatter.string(from: lastSlowAt))"
            }
            return text
        }
    }

    private static let state = OSAllocatedUnfairLock(initialState: Snapshot())

    /// Called once per callback with its start time; cheap when the event was fast.
    static func record(startedAt start: UInt64, type: CGEventType) {
        let elapsedMs = PHTVTimingService.machTimeToMs(mach_absolute_time() &- start)
        guard elapsedMs >= slowThresholdMs else { return }
        let now = Date()
        let shouldLog = state.withLock { snapshot -> Bool in
            snapshot.slowCount &+= 1
            snapshot.maxMs = max(snapshot.maxMs, elapsedMs)
            snapshot.lastSlowMs = elapsedMs
            snapshot.lastSlowAt = now
            snapshot.lastSlowType = Int64(type.rawValue)
            if let last = snapshot.lastLoggedAt, now.timeIntervalSince(last) < logIntervalSeconds {
                return false
            }
            snapshot.lastLoggedAt = now
            return true
        }
        if shouldLog {
            let app = PHTVCacheStateService.cachedFocusedBundleId() ?? "unknown"
            PHTVPublicLog.runtime.notice(
                "[EventTap] slow callback: \(elapsedMs, privacy: .public) ms (event type \(type.rawValue, privacy: .public), app \(app, privacy: .public))")
        }
    }

    static func snapshot() -> Snapshot {
        state.withLock { $0 }
    }
}
