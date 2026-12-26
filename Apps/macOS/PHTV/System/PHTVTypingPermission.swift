//
//  PHTVTypingPermission.swift
//  PHTV
//
//  The one place that decides whether macOS lets PHTV type.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import ApplicationServices
import CoreGraphics
import Foundation
import os

/// How much of the typing permission PHTV has.
enum PHTVTypingPermissionGrant: String, Equatable, Sendable {
    /// Not allowed yet.
    case missing
    /// Allowed for a few apps only: "Choose Apps" on macOS 27.3. The keyboard
    /// tap can still be created, but macOS never sends it a key.
    case chosenAppsOnly
    /// macOS hints at "a few apps only" and no key has settled it yet.
    case unconfirmed
    /// Allowed everywhere, which is what an input method needs.
    case full

    /// The keyboard tap is worth running. A hint alone never stops anyone
    /// from typing.
    var allowsTyping: Bool { self == .full || self == .unconfirmed }
}

/// macOS lists the permission as "Accessibility" (macOS 26 and earlier),
/// "Device Control and Data Access" (27.0–27.2) or "System & App Protection
/// Override" (27.3 and later).
enum PHTVTypingPermission {
    /// What macOS says when asked.
    enum Answer: Equatable, Sendable {
        case denied
        /// "Yes, but not for every app."
        case limited
        case allowed
    }

    static func grant() -> PHTVTypingPermissionGrant {
        let answer = currentAnswer()
        if answer != .limited { proof.withLock { $0 = PHTVKeyboardTapProof() } }
        let receivesKeys = proof.withLock { $0.receivesKeys }
        let grant = resolve(answer: answer, tapReceivesKeys: receivesKeys)
        PHTVAXQueryGate.isPermitted = grant.allowsTyping
        note(answer, receivesKeys: receivesKeys, grant: grant)
        return grant
    }

    /// True when PHTV may type in every app, as far as anyone can tell.
    static func isTrusted() -> Bool {
        grant().allowsTyping
    }

    /// For bug reports, which are always in English.
    static var reportDescription: String {
        let pane = PHTVSystemSettingsLabels.builtIn(
            language: .english,
            operatingSystemVersion: ProcessInfo.processInfo.operatingSystemVersion
        ).permissionPane
        switch grant() {
        case .full: return "✅ Granted (\(pane))"
        case .unconfirmed: return "✅ Granted, not confirmed (\(pane))"
        case .chosenAppsOnly: return "⚠️ Chosen apps only (\(pane))"
        case .missing: return "❌ Denied (\(pane))"
        }
    }

    /// "Limited" is believed only when a real key stays away as well. Reading
    /// it wrongly would switch typing off for someone who did everything right.
    static func resolve(answer: Answer, tapReceivesKeys: Bool?) -> PHTVTypingPermissionGrant {
        switch answer {
        case .denied: return .missing
        case .allowed: return .full
        case .limited:
            switch tapReceivesKeys {
            case true?: return .full
            case false?: return .chosenAppsOnly
            case nil: return .unconfirmed
            }
        }
    }

    /// Since macOS 27.3, `AXIsProcessTrusted` answers true as soon as one app
    /// is allowed, so it takes a second question to tell the two grants apart.
    static func answer(
        isTrusted: Bool,
        isTrustedForAllApps: () -> Bool?,
        canPostEvents: () -> Bool
    ) -> Answer {
        guard isTrusted else { return .denied }
        guard let allApps = isTrustedForAllApps() else { return .allowed }
        return allApps || canPostEvents() ? .allowed : .limited
    }

    /// Tells macOS that PHTV wants the permission. Older versions show a
    /// prompt; macOS 27.3 shows nothing and lists PHTV under "Recently
    /// Requested" in the + menu of the pane.
    static func request() {
        // Literal value of kAXTrustedCheckOptionPrompt (the global is not concurrency-safe in Swift 6).
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt" as CFString: true] as CFDictionary)
        recentRequest.withLock { $0.requestedAt = Date() }
    }

    private static let recentRequest = OSAllocatedUnfairLock(initialState: PHTVRecentPermissionRequest())

    /// The + menu of macOS 27.3 still offers PHTV.
    static var isRecentlyRequested: Bool {
        recentRequest.withLock { $0.isListed(now: Date()) }
    }

    /// Asks again before macOS stops offering PHTV. Only for macOS 27.3 and
    /// later, where asking shows nothing on screen.
    static func renewRequestIfNeeded() {
        guard recentRequest.withLock({ $0.needsRenewal(now: Date()) }) else { return }
        request()
    }

    // MARK: - Settling an unclear answer

    private static let proof = OSAllocatedUnfairLock(initialState: PHTVKeyboardTapProof())

    /// Sends a key through a tap of its own when macOS answers "limited".
    /// Cheap to call often: it does nothing when the answer is clear, or when
    /// the last key is recent enough. Returns true when `grant()` changed.
    @discardableResult
    static func settleUnclearAnswer() async -> Bool {
        guard currentAnswer() == .limited else { return false }
        let before = grant()
        let now = ProcessInfo.processInfo.systemUptime
        guard proof.withLock({ $0.begin(at: now) }) else { return false }
        _ = await testKeyboardTap()
        return grant() != before
    }

    private static let lastNote = OSAllocatedUnfairLock(initialState: "")

    /// One line per change, for reading a report with `log show`.
    private static func note(_ answer: Answer, receivesKeys: Bool?, grant: PHTVTypingPermissionGrant) {
        let keys = receivesKeys.map { $0 ? "yes" : "no" } ?? "untested"
        let line = "permission answer=\(answer) keys=\(keys) grant=\(grant.rawValue)"
        let isNew = lastNote.withLock { last in
            defer { last = line }
            return last != line
        }
        if isNew { PHTVPublicLog.runtime.notice("[Runtime] \(line, privacy: .public)") }
    }

    /// Runs the self-test and remembers what it showed.
    static func testKeyboardTap() async -> PHTVKeyboardTapSelfTest.Outcome {
        let outcome = await PHTVKeyboardTapSelfTest.run()
        let now = ProcessInfo.processInfo.systemUptime
        proof.withLock { $0.finish(outcome, at: now) }
        return outcome
    }

    // MARK: - Asking macOS

    private static func currentAnswer() -> Answer {
        answer(
            isTrusted: AXIsProcessTrusted(),
            isTrustedForAllApps: isTrustedForAllApps,
            canPostEvents: { CGPreflightPostEventAccess() }
        )
    }

    /// Nil on macOS versions without per-app access.
    private static func isTrustedForAllApps() -> Bool? {
        guard let allAppsOption else { return nil }
        return AXIsProcessTrustedWithOptions([allAppsOption.key: allAppsOption.value] as CFDictionary)
    }

    /// `kAXTrustedCheckOptionTargetBundleIdentifier` and
    /// `kAXTrustedCheckTargetAllApplications`, new in macOS 27.3. Looked up at
    /// run time so PHTV also builds with older SDKs.
    private static let allAppsOption: (key: String, value: String)? = {
        guard let key = stringConstant("kAXTrustedCheckOptionTargetBundleIdentifier"),
              let value = stringConstant("kAXTrustedCheckTargetAllApplications") else {
            return nil
        }
        return (key, value)
    }()

    private static func stringConstant(_ symbol: String) -> String? {
        let defaultHandle = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
        guard let address = dlsym(defaultHandle, symbol) else { return nil }
        return address.assumingMemoryBound(to: CFString?.self).pointee as String?
    }
}
