//
//  PHTVCacheStateService.swift
//  PHTV
//
//  Answers of macOS that a key would otherwise wait for.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Darwin
import os

enum PHTVCacheStateService {
    // MARK: - The app of a process

    private struct Processes {
        /// "" for a process that belongs to no app.
        var bundleIds: [Int32: String] = [:]
        var clearedAt: UInt64 = 0
    }

    private static let processes = OSAllocatedUnfairLock(initialState: Processes())
    /// macOS gives the number of a process to another one some day.
    private static let processCacheMs: UInt64 = 60_000

    #if PHTV_TEST_HOST
    /// Lets a test name the app its keys go to.
    static func setTestBundleId(_ bundleId: String, forPID pid: Int32) {
        processes.withLock {
            $0.clearedAt = mach_absolute_time()
            $0.bundleIds[pid] = bundleId
        }
    }
    #endif

    static func bundleIdFromPID(_ pid: Int32, skipAccessibility: Bool) -> String? {
        guard pid > 0 else { return nil }
        let now = mach_absolute_time()
        let known = processes.withLock { processes -> String? in
            if processes.clearedAt == 0 || PHTVTimingService.elapsedMs(from: processes.clearedAt, to: now) > processCacheMs {
                processes = Processes(clearedAt: now)
            }
            return processes.bundleIds[pid]
        }
        if let known { return known.isEmpty ? nil : known }

        let bundleId: String?
        if let app = NSRunningApplication(processIdentifier: pid) {
            bundleId = app.bundleIdentifier
        } else {
            bundleId = skipAccessibility ? nil : executablePath(of: pid).flatMap(bundleIdentifier(ofExecutable:))
        }
        processes.withLock { $0.bundleIds[pid] = bundleId ?? "" }
        return bundleId
    }

    static func invalidatePIDCache() { processes.withLock { $0 = Processes() } }

    static func executablePath(of pid: pid_t) -> String? {
        var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &path, UInt32(path.count))
        return length > 0 ? String(decoding: path.prefix(Int(length)), as: UTF8.self) : nil
    }

    private static func bundleIdentifier(ofExecutable path: String) -> String? {
        if let bundleId = bundleIdentifierFromAppPath(path) { return bundleId }
        if path.contains("Spotlight") { return "com.apple.Spotlight" }
        if path.contains("SystemUIServer") { return "com.apple.systemuiserver" }
        if path.contains("Launchpad") { return "com.apple.launchpad.launcher" }
        return nil
    }

    static func bundleIdentifierFromAppPath(_ path: String) -> String? {
        guard let end = path.range(of: ".app", options: .backwards)?.upperBound else { return nil }
        let app = String(path[..<end])
        if let bundle = Bundle(path: app) { return bundle.bundleIdentifier }
        return NSDictionary(contentsOfFile: app + "/Contents/Info.plist")?["CFBundleIdentifier"] as? String
    }

    // MARK: - Keys of other keyboard layouts

    private static let unknownKey: UInt16 = .max
    private static let layout = OSAllocatedUnfairLock(initialState: [UInt16](repeating: unknownKey, count: 256))

    /// `UInt16.max` when it is not known yet.
    static func cachedLayoutConversion(_ keycode: UInt16) -> UInt16 {
        layout.withLock { keycode < $0.count ? $0[Int(keycode)] : unknownKey }
    }

    static func setCachedLayoutConversion(_ keycode: UInt16, result: UInt16) {
        layout.withLock { if keycode < $0.count { $0[Int(keycode)] = result } }
    }

    static func invalidateLayoutCache() {
        layout.withLock { $0 = [UInt16](repeating: unknownKey, count: 256) }
    }
}
