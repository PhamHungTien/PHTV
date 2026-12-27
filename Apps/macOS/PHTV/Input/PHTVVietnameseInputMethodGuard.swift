//
//  PHTVVietnameseInputMethodGuard.swift
//  PHTV
//
//  Keeps PHTV and another Vietnamese input method from typing together.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import os

/// Of PHTV and another Vietnamese input method, only one may type.
///
/// macOS sends every key through the selected input method, in another
/// process. Backspaces and plain letters from PHTV make that trip, the
/// accented letters do not. Native text views wait for each key, but web pages
/// in Safari and other WebKit apps take keys as they finish: the accented
/// letter arrives first and PHTV's own Backspace deletes it, so "báo tiền"
/// comes out as "bao tiin".
///
/// The user decides which one types, and the last choice counts:
/// - Another input method chosen in macOS gets the keys at once. PHTV never
///   takes the keyboard back by itself. Up to 3.7.23 it did, even while it
///   received no keys, and then nothing on the Mac could type Vietnamese.
/// - Choosing PHTV (starting it, turning Vietnamese on, the menu item) puts
///   the keyboard on a plain layout, as soon as PHTV can really type.
@MainActor
final class PHTVVietnameseInputMethodGuard {
    static let shared = PHTVVietnameseInputMethodGuard()

    /// The other input method types while PHTV is set to Vietnamese.
    struct Conflict: Equatable {
        let explanation: String
        /// The plain layout PHTV types on; nil when none is turned on.
        let layoutName: String?
    }

    private let control: PHTVInputSourceControl
    private let typesVietnamese: () -> Bool
    private let receivesKeys: () -> Bool
    private let isStandInTyping: () -> Bool
    /// The user chose PHTV while the other input method was selected.
    private var wantsKeyboard = false
    private(set) var switchCount = 0

    init(
        control: PHTVInputSourceControl = .system,
        typesVietnamese: @escaping () -> Bool = { PHTVManager.currentLanguage() != 0 },
        receivesKeys: @escaping () -> Bool = {
            // Without a running event tap, or while macOS withholds the keys,
            // the other input method is the only one that works.
            PHTVManager.isEventTapEnabled() && !PHTVSecureInputService.isEnabled
        },
        isStandInTyping: @escaping () -> Bool = { PHTVStandInTypist.shared.isTyping }
    ) {
        self.control = control
        self.typesVietnamese = typesVietnamese
        self.receivesKeys = receivesKeys
        self.isStandInTyping = isStandInTyping
    }

    /// The user wants PHTV to type. When it cannot yet, the keyboard changes
    /// once it can, unless the user makes another choice before that.
    func choosePHTV(reason: String) {
        wantsKeyboard = true
        refresh(reason: reason)
    }

    /// Called when the input source changes and by the regular health check.
    func refresh(reason: String, sourceChanged: Bool = false) {
        guard let current = control.current(), current.composesVietnamese else {
            wantsKeyboard = false
            Self.publish(otherIsSelected: false)
            return
        }
        if isStandInTyping() {
            // PHTV asked it to type, so this is not a choice of the user.
            Self.publish(otherIsSelected: true)
            return
        }
        if sourceChanged {
            wantsKeyboard = false
        }
        if wantsKeyboard, typesVietnamese(), receivesKeys(), takeKeyboard(from: current, reason: reason) {
            Self.publish(otherIsSelected: false)
            return
        }
        if Self.publish(otherIsSelected: true) {
            log("\(reason): \(current.identifier) types, PHTV leaves the keys alone")
        }
    }

    /// Tried once for each choice, so PHTV and macOS never take turns.
    private func takeKeyboard(from other: PHTVInputSourceDescriptor, reason: String) -> Bool {
        wantsKeyboard = false
        guard let layout = control.latinLayout(), !layout.isInputMethod else {
            log("\(reason): no plain layout is turned on")
            return false
        }
        guard control.select(layout.identifier), control.current()?.composesVietnamese != true else {
            log("\(reason): could not change \(other.identifier) to \(layout.identifier)")
            return false
        }
        switchCount += 1
        log("\(reason): keyboard changed from \(other.identifier) to \(layout.identifier)")
        return true
    }

    /// What the menu offers: PHTV could type, but another input method does.
    var conflict: Conflict? {
        guard let current = control.current(), current.composesVietnamese,
              !isStandInTyping(), typesVietnamese(), receivesKeys() else { return nil }
        return Conflict(
            explanation: L("Bạn đang chọn bộ gõ \(current.name) của macOS nên PHTV nhường để không gõ trùng."),
            layoutName: control.latinLayout()?.name)
    }

    /// One line for bug reports: a report is written from PHTV's own window,
    /// where the keyboard may differ from the one the user was typing with.
    var reportDescription: String {
        let others = control.enabledVietnameseInputMethods().map(\.name)
        guard !others.isEmpty || switchCount > 0 else { return "Không có" }
        let state = Self.otherIsSelected ? "PHTV đang nhường" : "PHTV đang gõ"
        return "\(others.isEmpty ? "đã gỡ" : others.joined(separator: ", ")) – \(state), đã chuyển về bàn phím thường \(switchCount) lần"
    }

    private func log(_ message: String) {
        PHTVPublicLog.runtime.notice("[InputSource] \(message, privacy: .public)")
    }

    // MARK: - Event tap thread

    private struct TapState {
        var otherIsSelected = false
        var checkedAt: UInt64 = 0
        var isChecking = false
    }

    private nonisolated static let tapState = OSAllocatedUnfairLock(initialState: TapState())
    /// Keys left to the other input method ask this often whether it is still
    /// selected, so a change PHTV never heard of cannot keep it silent.
    private nonisolated static let recheckMs: UInt64 = 300

    nonisolated static var otherIsSelected: Bool {
        tapState.withLock { $0.otherIsSelected }
    }

    /// Tells the event tap; returns whether anything changed.
    @discardableResult
    private nonisolated static func publish(otherIsSelected: Bool) -> Bool {
        let changed = tapState.withLock { state in
            let changed = state.otherIsSelected != otherIsSelected
            state.otherIsSelected = otherIsSelected
            state.checkedAt = mach_absolute_time()
            return changed
        }
        // The engine did not see the keys typed with the other input method.
        if changed { PHTVManager.requestNewSession() }
        return changed
    }

    /// The input source may change without PHTV hearing of it, so the periodic
    /// language check reports what it saw.
    nonisolated static func noteCurrentSource(composesVietnamese: Bool) {
        publish(otherIsSelected: composesVietnamese)
    }

    /// Whether the key belongs to the other input method.
    nonisolated static func leavesKeyToOtherInputMethod() -> Bool {
        let now = mach_absolute_time()
        let (leaves, asks) = tapState.withLock { state -> (Bool, Bool) in
            guard state.otherIsSelected else { return (false, false) }
            let asks = !state.isChecking && PHTVTimingService.elapsedMs(from: state.checkedAt, to: now) >= recheckMs
            if asks { state.isChecking = true }
            return (true, asks)
        }
        if asks {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    shared.refresh(reason: "typing")
                    tapState.withLock { $0.isChecking = false }
                }
            }
        }
        return leaves
    }
}
