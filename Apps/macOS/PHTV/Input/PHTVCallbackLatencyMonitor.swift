//
//  PHTVCallbackLatencyMonitor.swift
//  PHTV
//
//  Measures how long the event tap callback holds keystrokes.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import CoreGraphics
import Foundation
import os

/// How long PHTV keeps a key before the app gets it. Someone who types fast
/// presses the next key after 50 ms, and a key held that long is felt as lag.
///
/// Much longer, and macOS disables the event tap
/// (kCGEventTapDisabledByTimeout). PHTV re-enables it at once, but the keys
/// typed in between reach the app without accents. So slow callbacks are also
/// logged, where users and bug reports can see them.
enum PHTVCallbackLatencyMonitor {
    /// A keystroke held this long is noticeable and is on its way to a timeout.
    static let slowThresholdMs: UInt64 = 150
    private static let logIntervalSeconds: TimeInterval = 30
    /// The upper ends of the ranges that keys are counted in, in ms.
    static let steps: [Double] = [1, 2, 5, 10, 20, 50, 150]

    struct Snapshot: Equatable {
        var slowCount: UInt = 0
        var maxMs: UInt64 = 0
        var lastSlowMs: UInt64 = 0
        var lastSlowAt: Date?
        var lastSlowType: Int64 = 0
        var lastLoggedAt: Date?
        /// Keys held no longer than each of the steps, and longer than all.
        var keys = [UInt](repeating: 0, count: steps.count + 1)
        /// The longest hold, and the app that the key was for.
        var longestMs = 0.0
        var longestApp: String?

        var keyCount: UInt { keys.reduce(0, +) }

        mutating func noteKey(heldMs ms: Double, app: () -> String?) {
            keys[steps.firstIndex { ms <= $0 } ?? steps.count] &+= 1
            guard ms > longestMs else { return }
            longestMs = ms
            longestApp = app()
        }

        /// So many ms cover this share of the keys. Nil when it is more than
        /// the last step.
        func holdMs(covering share: Double) -> Double? {
            var seen: UInt = 0
            for (step, count) in zip(steps, keys) {
                seen += count
                if Double(seen) >= Double(keyCount) * share { return step }
            }
            return nil
        }

        var reportDescription: String {
            var parts: [String] = []
            if keyCount > 0 {
                func name(_ share: Double) -> String { holdMs(covering: share).map { "≤ \(Int($0)) ms" } ?? "> \(Int(steps.last!)) ms" }
                parts.append("\(keyCount) keys, half \(name(0.5)), 99% \(name(0.99)), longest \(Int(longestMs.rounded(.up))) ms"
                    + (longestApp.map { " in \($0)" } ?? ""))
            }
            guard slowCount > 0 else { return (parts + ["no slow events"]).joined(separator: "; ") }
            var text = "\(slowCount) over \(PHTVCallbackLatencyMonitor.slowThresholdMs) ms, max \(maxMs) ms"
            if let lastSlowAt {
                let formatter = DateFormatter()
                formatter.dateFormat = "MM-dd HH:mm:ss"
                text += ", last \(lastSlowMs) ms at \(formatter.string(from: lastSlowAt))"
            }
            return (parts + [text]).joined(separator: "; ")
        }
    }

    private static let state = OSAllocatedUnfairLock(initialState: Snapshot())

    /// Called once per callback with its start time; cheap when the event was fast.
    static func record(startedAt start: UInt64, type: CGEventType) {
        let elapsedUs = PHTVTimingService.machTimeToUs(mach_absolute_time() &- start)
        if type == .keyDown {
            state.withLock { $0.noteKey(heldMs: Double(elapsedUs) / 1000) { PHTVFocusedPlace.lastBundleId } }
        }
        let elapsedMs = elapsedUs / 1000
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
            let app = PHTVFocusedPlace.lastBundleId ?? "unknown"
            PHTVPublicLog.runtime.notice(
                "[EventTap] slow callback: \(elapsedMs, privacy: .public) ms (event type \(type.rawValue, privacy: .public), app \(app, privacy: .public))")
        }
    }

    static func snapshot() -> Snapshot {
        state.withLock { $0 }
    }
}
