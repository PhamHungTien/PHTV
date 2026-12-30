//
//  PHTVEnglishCapitals.swift
//  PHTV
//
//  Sentences begin with a capital in English too. The engine does not follow
//  English words, so this does.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import CoreGraphics
import Foundation
import os

struct PHTVEnglishUppercaseState {
    /// The next letter begins a sentence…
    var pending: Bool
    /// …once a space comes: "phtv.vn" has no sentence after the dot.
    var needsSpaceConfirm: Bool
    /// More than one dot: the sentence goes on.
    var ellipsisContinuation = false
    /// The last key was a space. macOS turns the second of two into ". ".
    var trailingSpace = false

    static let idle = PHTVEnglishUppercaseState(pending: false, needsSpaceConfirm: false)
}

enum PHTVEnglishCapitals {
    private static let state = OSAllocatedUnfairLock(initialState: PHTVEnglishUppercaseState.idle)

    static func reset() { state.withLock { $0 = .idle } }

    /// Follows a key, and makes it a capital when a sentence begins with it.
    /// - Parameter beginsSentence: the text before the cursor says so.
    static func follow(
        _ event: CGEvent, keyCode: UInt16, flags: inout CGEventFlags, settings: PHTVRuntimeSettings, isExcluded: Bool,
        beginsSentence: Bool
    ) {
        let isShifted = flags.contains(.maskShift), isEnabled = settings.upperCaseFirstChar != 0
        let pressed = flags
        let isCapital = state.withLock { state in
            var (next, isCapital) = transition(
                state: state, keyCode: keyCode, flags: pressed, uppercaseEnabled: isEnabled, uppercaseExcluded: isExcluded,
                doubleSpacePeriodEnabled: settings.doubleSpacePeriod != 0)
            if beginsSentence, isEnabled, !isExcluded, !isShortcut(pressed) {
                if isLetterKey(keyCode) {
                    isCapital = isCapital || !isShifted && !pressed.contains(.maskAlphaShift)
                } else if let ending = sentenceEnd(keyCode, isShifted: isShifted) {
                    next = ending
                } else if keyCode == KEY_SPACE || isAroundSentence(keyCode, isShifted: isShifted) {
                    next = PHTVEnglishUppercaseState(pending: true, needsSpaceConfirm: false)
                }
            }
            state = isCapital ? .idle : next
            return isCapital
        }
        guard isCapital else { return }
        flags.insert(.maskShift)
        event.flags = flags
        var letter = EngineMacroKeyMap.character(for: UInt32(keyCode) | EngineBitMask.caps)
        if letter != 0 { event.keyboardSetUnicodeString(stringLength: 1, unicodeString: &letter) }
    }

    /// What a key means for the next letter, and whether it is a capital itself.
    static func transition(
        state: PHTVEnglishUppercaseState, keyCode: UInt16, flags: CGEventFlags, uppercaseEnabled: Bool, uppercaseExcluded: Bool,
        doubleSpacePeriodEnabled: Bool = false
    ) -> (nextState: PHTVEnglishUppercaseState, shouldForceUppercase: Bool) {
        guard uppercaseEnabled, !uppercaseExcluded else { return (.idle, false) }
        if isShortcut(flags) { return (state, false) }
        if doubleSpacePeriodEnabled, keyCode == KEY_SPACE, state.trailingSpace {
            return (PHTVEnglishUppercaseState(pending: true, needsSpaceConfirm: false, trailingSpace: true), false)
        }
        var (next, isCapital) = transition(from: state, keyCode: keyCode, flags: flags)
        next.trailingSpace = keyCode == KEY_SPACE
        return (next, isCapital)
    }

    private static func transition(
        from state: PHTVEnglishUppercaseState, keyCode: UInt16, flags: CGEventFlags
    ) -> (PHTVEnglishUppercaseState, Bool) {
        let isShifted = flags.contains(.maskShift)
        if state.ellipsisContinuation { return (keyCode == KEY_DOT || keyCode == KEY_SPACE ? state : .idle, false) }
        if let ending = sentenceEnd(keyCode, isShifted: isShifted) {
            guard state.pending, state.needsSpaceConfirm, keyCode == KEY_DOT, !isShifted else { return (ending, false) }
            return (PHTVEnglishUppercaseState(pending: false, needsSpaceConfirm: false, ellipsisContinuation: true), false)
        }
        guard state.pending else { return (state, false) }
        if keyCode == KEY_SPACE { return (PHTVEnglishUppercaseState(pending: true, needsSpaceConfirm: false), false) }
        if isAroundSentence(keyCode, isShifted: isShifted) { return (state, false) }
        return (.idle, isLetterKey(keyCode) && !state.needsSpaceConfirm && !isShifted && !flags.contains(.maskAlphaShift))
    }

    /// Return, a dot, "?" or "!".
    private static func sentenceEnd(_ keyCode: UInt16, isShifted: Bool) -> PHTVEnglishUppercaseState? {
        if keyCode == KEY_ENTER || keyCode == KEY_RETURN { return PHTVEnglishUppercaseState(pending: true, needsSpaceConfirm: false) }
        guard isShifted ? keyCode == KEY_SLASH || keyCode == KEY_1 : keyCode == KEY_DOT else { return nil }
        return PHTVEnglishUppercaseState(pending: true, needsSpaceConfirm: true)
    }

    /// Quotes and brackets around the first word.
    private static func isAroundSentence(_ keyCode: UInt16, isShifted: Bool) -> Bool {
        keyCode == KEY_QUOTE || keyCode == KEY_LEFT_BRACKET || keyCode == KEY_RIGHT_BRACKET
            || isShifted && (keyCode == KEY_9 || keyCode == KEY_0)
    }

    private static func isShortcut(_ flags: CGEventFlags) -> Bool {
        PHTVEventContextBridgeService.hasOtherControlKey(withFlags: flags.rawValue)
    }
}
