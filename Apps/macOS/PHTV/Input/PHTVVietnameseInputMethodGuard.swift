//
//  PHTVVietnameseInputMethodGuard.swift
//  PHTV
//
//  Keeps a second Vietnamese input method from composing together with PHTV.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Carbon
import Foundation
import os

/// What PHTV needs to know about one macOS input source.
struct PHTVInputSourceDescriptor: Equatable, Sendable {
    let identifier: String
    let name: String
    let primaryLanguage: String?
    /// True for an input method, false for a plain keyboard layout.
    let isInputMethod: Bool

    /// An input method that turns Telex or VNI keys into Vietnamese itself:
    /// the one built into macOS, or another app's. The "Vietnamese" keyboard
    /// layout only prints the letters on its keys, so it does not count.
    var composesVietnamese: Bool {
        isInputMethod && primaryLanguage == "vi"
    }
}

/// Decides what happens when another Vietnamese input method is selected.
///
/// macOS sends every key through the selected input method, in another
/// process. Backspaces and plain letters from PHTV make that trip, the
/// accented letters do not. Native text views wait for each key, but web pages
/// in Safari and other WebKit apps take keys as they finish: the accented
/// letter arrives first and PHTV's own Backspace deletes it, so "báo tiền"
/// comes out as "bao tiin". One of the two has to stop.
enum PHTVVietnameseInputMethodPolicy {
    enum Action: Equatable {
        case none
        /// Only PHTV composes: put the keyboard back on this plain layout.
        case selectLayout(PHTVInputSourceDescriptor)
        /// Only the other input method composes: PHTV lets the keys through.
        case stepAside(StepAsideReason)
    }

    enum StepAsideReason: Equatable {
        case noPlainLayout
        case chosenAgain
    }

    /// Choosing the other input method again this many times in a row means
    /// the user, or another tool, really wants it.
    static let maxSwitches = 3
    static let switchWindow: TimeInterval = 10

    static func action(
        current: PHTVInputSourceDescriptor?,
        isTypingVietnamese: Bool,
        layout: PHTVInputSourceDescriptor?,
        recentSwitches: [Date],
        now: Date
    ) -> Action {
        // In English mode PHTV composes nothing, so the other one may.
        guard let current, current.composesVietnamese, isTypingVietnamese else { return .none }
        guard let layout, !layout.isInputMethod else { return .stepAside(.noPlainLayout) }
        let recent = recentSwitches.filter { now.timeIntervalSince($0) < switchWindow }
        return recent.count < maxSwitches ? .selectLayout(layout) : .stepAside(.chosenAgain)
    }
}

/// Reads and changes the macOS input source. TIS calls need the main thread.
@MainActor
struct PHTVInputSourceControl {
    var current: () -> PHTVInputSourceDescriptor?
    /// The plain Latin layout used last (ABC, U.S., …), if it is turned on.
    var latinLayout: () -> PHTVInputSourceDescriptor?
    /// Selects a source that is turned on; false when macOS refuses.
    var select: (_ identifier: String) -> Bool
    /// The other Vietnamese input methods the user has turned on.
    var enabledVietnameseInputMethods: () -> [PHTVInputSourceDescriptor]

    static let system = PHTVInputSourceControl(
        current: {
            TISCopyCurrentKeyboardInputSource()?.takeRetainedValue().phtvDescriptor
        },
        latinLayout: {
            let lastUsed = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()
            if let lastUsed, lastUsed.phtvFlag(kTISPropertyInputSourceIsEnabled) {
                return lastUsed.phtvDescriptor
            }
            return enabledSources().first {
                $0.phtvFlag(kTISPropertyInputSourceIsASCIICapable) &&
                    $0.phtvDescriptor?.isInputMethod == false
            }?.phtvDescriptor
        },
        select: { identifier in
            guard let source = enabledSources().first(where: { $0.phtvDescriptor?.identifier == identifier }) else {
                return false
            }
            return TISSelectInputSource(source) == noErr
        },
        enabledVietnameseInputMethods: {
            // Leaves out the entry that only groups Telex, VNI and the others.
            enabledSources()
                .filter { $0.phtvFlag(kTISPropertyInputSourceIsSelectCapable) }
                .compactMap(\.phtvDescriptor)
                .filter(\.composesVietnamese)
        })

    private static func enabledSources() -> [TISInputSource] {
        TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] ?? []
    }
}

extension TISInputSource {
    func phtvProperty(_ key: CFString) -> AnyObject? {
        guard let value = TISGetInputSourceProperty(self, key) else { return nil }
        return Unmanaged<AnyObject>.fromOpaque(value).takeUnretainedValue()
    }

    func phtvFlag(_ key: CFString) -> Bool {
        (phtvProperty(key) as? NSNumber)?.boolValue ?? false
    }

    var phtvDescriptor: PHTVInputSourceDescriptor? {
        guard let identifier = phtvProperty(kTISPropertyInputSourceID) as? String else { return nil }
        let type = phtvProperty(kTISPropertyInputSourceType) as? String
        return PHTVInputSourceDescriptor(
            identifier: identifier,
            name: phtvProperty(kTISPropertyLocalizedName) as? String ?? identifier,
            primaryLanguage: (phtvProperty(kTISPropertyInputSourceLanguages) as? [String])?.first,
            isInputMethod: type != kTISTypeKeyboardLayout as String)
    }
}

/// While PHTV types Vietnamese, puts the keyboard back on a plain layout
/// whenever another Vietnamese input method is selected.
@MainActor
final class PHTVVietnameseInputMethodGuard {
    static let shared = PHTVVietnameseInputMethodGuard()

    /// What the PHTV menu says about the other input method.
    struct Notice: Equatable {
        let title: String
        let hint: String
        /// The layout the menu offers to change to.
        let layoutName: String?
    }

    /// How long the menu explains a change PHTV made on its own.
    static let noticeDuration: TimeInterval = 15 * 60

    private struct Switch {
        let date: Date
        let from: PHTVInputSourceDescriptor
        let to: PHTVInputSourceDescriptor
    }

    private let control: PHTVInputSourceControl
    private let isTypingVietnamese: () -> Bool
    private let now: () -> Date
    private var recentSwitches: [Date] = []
    /// The other input method was chosen again and again: leave it alone
    /// until the user changes back from the menu.
    private var otherIsPreferred = false
    private var lastSwitch: Switch?
    private(set) var switchCount = 0

    init(
        control: PHTVInputSourceControl = .system,
        isTypingVietnamese: @escaping () -> Bool = {
            // Without a running event tap PHTV types nothing, and the other
            // input method is then the only one that works.
            PHTVManager.currentLanguage() != 0 && PHTVManager.isEventTapEnabled()
        },
        now: @escaping () -> Date = Date.init
    ) {
        self.control = control
        self.isTypingVietnamese = isTypingVietnamese
        self.now = now
    }

    /// Called when the input source changes, when monitoring starts, and from
    /// the first key typed while the other input method is selected.
    func refresh(reason: String) {
        let current = control.current()
        let otherIsSelected = current?.composesVietnamese == true
        if otherIsSelected && otherIsPreferred {
            publish(isSelected: true, stepsAside: true)
            return
        }
        let action = PHTVVietnameseInputMethodPolicy.action(
            current: current,
            isTypingVietnamese: isTypingVietnamese(),
            layout: otherIsSelected ? control.latinLayout() : nil,
            recentSwitches: recentSwitches,
            now: now())

        switch action {
        case .none:
            publish(isSelected: otherIsSelected, stepsAside: false)
        case .stepAside(let why):
            otherIsPreferred = why == .chosenAgain
            if publish(isSelected: true, stepsAside: true) {
                log("\(reason): stepping aside for \(current?.identifier ?? "?") (\(why))")
            }
        case .selectLayout(let layout):
            if let current { change(from: current, to: layout, reason: reason) }
        }
    }

    /// The menu item: the user asked for it, so earlier attempts don't count.
    func useLatinLayout() {
        recentSwitches.removeAll()
        otherIsPreferred = false
        guard let current = control.current(), current.composesVietnamese,
              let layout = control.latinLayout() else { return }
        change(from: current, to: layout, reason: "menu")
    }

    private func change(
        from current: PHTVInputSourceDescriptor,
        to layout: PHTVInputSourceDescriptor,
        reason: String
    ) {
        let date = now()
        recentSwitches = recentSwitches.filter {
            date.timeIntervalSince($0) < PHTVVietnameseInputMethodPolicy.switchWindow
        } + [date]
        guard control.select(layout.identifier), control.current()?.composesVietnamese != true else {
            publish(isSelected: true, stepsAside: true)
            log("\(reason): could not change \(current.identifier) to \(layout.identifier), stepping aside")
            return
        }
        switchCount += 1
        lastSwitch = Switch(date: date, from: current, to: layout)
        publish(isSelected: false, stepsAside: false)
        log("\(reason): \(current.identifier) was on with PHTV, keyboard changed to \(layout.identifier)")
    }

    var notice: Notice? {
        if Self.stepsAside, let current = control.current(), current.composesVietnamese {
            let layout = control.latinLayout()
            return Notice(
                title: L("Bộ gõ \(current.name) của macOS đang bật"),
                hint: layout == nil
                    ? L("PHTV đang nhường để không gõ trùng. Thêm bàn phím ABC trong Cài đặt hệ thống › Bàn phím rồi chọn nó.")
                    : L("PHTV đang nhường để không gõ trùng."),
                layoutName: layout?.name)
        }
        guard let lastSwitch, now().timeIntervalSince(lastSwitch.date) < Self.noticeDuration else { return nil }
        return Notice(
            title: L("Đã chuyển bàn phím macOS về \(lastSwitch.to.name)"),
            hint: L("Bộ gõ \(lastSwitch.from.name) bật cùng PHTV làm sai chữ. Muốn dùng nó thì chọn Tiếng Anh ở dưới."),
            layoutName: nil)
    }

    /// One line for bug reports: a report is written from PHTV's own window,
    /// where the keyboard may differ from the one the user was typing with.
    var reportDescription: String {
        let others = control.enabledVietnameseInputMethods().map(\.name)
        guard !others.isEmpty || switchCount > 0 else { return "Không có" }
        let state = Self.stepsAside ? "PHTV đang nhường" : "PHTV đã chuyển về bàn phím thường \(switchCount) lần"
        return "\(others.isEmpty ? "đã gỡ" : others.joined(separator: ", ")) – \(state)"
    }

    /// Tells the event tap; returns whether PHTV began or stopped standing aside.
    @discardableResult
    private func publish(isSelected: Bool, stepsAside: Bool) -> Bool {
        let changed = Self.tapState.withLock { state in
            let changed = state.stepsAside != stepsAside
            state.isSelected = isSelected
            state.stepsAside = stepsAside
            return changed
        }
        // The engine did not see the keys typed while PHTV stood aside.
        if changed { PHTVManager.requestNewSession() }
        return changed
    }

    private func log(_ message: String) {
        PHTVPublicLog.runtime.notice("[InputSource] \(message, privacy: .public)")
    }

    // MARK: - Event tap thread

    private struct TapState {
        var isSelected = false
        var stepsAside = false
        var isRefreshing = false
    }

    private nonisolated static let tapState = OSAllocatedUnfairLock(initialState: TapState())

    private nonisolated static var stepsAside: Bool {
        tapState.withLock { $0.stepsAside }
    }

    /// The input source may change without PHTV hearing of it, so the periodic
    /// language check reports what it saw.
    nonisolated static func noteCurrentSource(composesVietnamese: Bool) {
        tapState.withLock { $0.isSelected = composesVietnamese }
    }

    /// Whether the key belongs to the other input method. If PHTV was in
    /// English when that one was selected, the keyboard still has to change:
    /// the first Vietnamese key asks for it.
    nonisolated static func leavesKeyToOtherInputMethod() -> Bool {
        let (stepsAside, needsRefresh) = tapState.withLock { state -> (Bool, Bool) in
            guard state.isSelected else { return (false, false) }
            guard !state.stepsAside else { return (true, false) }
            let ask = !state.isRefreshing
            state.isRefreshing = true
            return (false, ask)
        }
        if needsRefresh {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    shared.refresh(reason: "typing")
                    tapState.withLock { $0.isRefreshing = false }
                }
            }
        }
        return stepsAside
    }
}
