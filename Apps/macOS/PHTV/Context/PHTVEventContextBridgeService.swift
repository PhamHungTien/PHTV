//
//  PHTVEventContextBridgeService.swift
//  PHTV
//
//  Follows Shift, Control, Option, Command and Fn: which of them are down, and
//  whether one was pressed on its own.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import ApplicationServices
import Foundation
import Darwin

@objcMembers
final class PHTVModifierTransitionResultBox: NSObject {
    let shouldAttemptRestore: Bool
    let releaseAction: Int32
    let shouldUpdateLanguage: Bool
    let language: Int32

    init(shouldAttemptRestore: Bool,
         releaseAction: Int32,
         shouldUpdateLanguage: Bool,
         language: Int32) {
        self.shouldAttemptRestore = shouldAttemptRestore
        self.releaseAction = releaseAction
        self.shouldUpdateLanguage = shouldUpdateLanguage
        self.language = language
    }
}

@objcMembers
final class PHTVEventContextBridgeService: NSObject {
    @objc(handleModifierPressWithFlags:keyCode:restoreOnEscape:customEscapeKey:pauseKeyEnabled:pauseKeyCode:currentLanguage:switchHotkey:switchHotkey2:)
    class func handleModifierPress(withFlags flags: UInt64,
                                   keyCode: UInt16,
                                   restoreOnEscape: Int32,
                                   customEscapeKey: Int32,
                                   pauseKeyEnabled: Int32,
                                   pauseKeyCode: Int32,
                                   currentLanguage: Int32,
                                   switchHotkey: Int32,
                                   switchHotkey2: Int32) -> PHTVModifierTransitionResultBox {
        let isSwitch1Single = PHTVHotkeyService.singleModifierHotkeyStatus(switchHotkey, matchesKeyCode: keyCode, flags: flags)
        let isSwitch2Single = PHTVHotkeyService.singleModifierHotkeyStatus(switchHotkey2, matchesKeyCode: keyCode, flags: flags)
        if isSwitch1Single || isSwitch2Single {
            let pressedKey = PHTVModifierRuntimeStateService.singleModifierSwitchPressedKeyValue()
            if pressedKey == 0 {
                PHTVModifierRuntimeStateService.setSingleModifierSwitchPressedKeyValue(keyCode)
                PHTVModifierRuntimeStateService.setKeyPressedWhileSingleModifierHeldValue(false)
            } else if pressedKey != keyCode {
                PHTVModifierRuntimeStateService.setKeyPressedWhileSingleModifierHeldValue(true)
            }
        } else {
            if PHTVModifierRuntimeStateService.singleModifierSwitchPressedKeyValue() != 0 {
                PHTVModifierRuntimeStateService.setKeyPressedWhileSingleModifierHeldValue(true)
            }
        }

        let transition = PHTVHotkeyService.modifierPressTransition(
            forFlags: flags,
            restoreOnEscape: restoreOnEscape,
            customEscapeKey: customEscapeKey,
            keyPressedWithRestoreModifier: PHTVModifierRuntimeStateService.keyPressedWithRestoreModifierValue(),
            restoreModifierPressed: PHTVModifierRuntimeStateService.restoreModifierPressedValue(),
            pauseKeyEnabled: pauseKeyEnabled,
            pauseKeyCode: pauseKeyCode,
            pausePressed: PHTVModifierRuntimeStateService.pausePressedValue(),
            currentLanguage: currentLanguage,
            savedLanguage: PHTVModifierRuntimeStateService.savedLanguageValue()
        )

        PHTVModifierRuntimeStateService.setLastFlagsValue(transition.lastFlags)
        PHTVModifierRuntimeStateService.setKeyPressedWithRestoreModifierValue(transition.keyPressedWithRestoreModifier)
        PHTVModifierRuntimeStateService.setRestoreModifierPressedValue(transition.restoreModifierPressed)
        PHTVModifierRuntimeStateService.setKeyPressedWhileSwitchModifiersHeldValue(transition.keyPressedWhileSwitchModifiersHeld)
        PHTVModifierRuntimeStateService.setKeyPressedWhileEmojiModifiersHeldValue(transition.keyPressedWhileEmojiModifiersHeld)
        PHTVModifierRuntimeStateService.setPausePressedValue(transition.pausePressed)
        PHTVModifierRuntimeStateService.setSavedLanguageValue(transition.savedLanguage)

        return PHTVModifierTransitionResultBox(
            shouldAttemptRestore: false,
            releaseAction: PHTVModifierReleaseAction.none.rawValue,
            shouldUpdateLanguage: transition.shouldUpdateLanguage,
            language: transition.language
        )
    }

    /// `oldFlags` are the modifiers that were down. `shortcutFlags` are those
    /// that still count for a shortcut made of modifiers alone: none, once
    /// another key or a click came in between.
    class func handleModifierRelease(oldFlags: UInt64,
                                     newFlags: UInt64,
                                     shortcutFlags: UInt64? = nil,
                                     keyCode: UInt16,
                                     restoreOnEscape: Int32,
                                     customEscapeKey: Int32,
                                     switchHotkey: Int32,
                                     switchHotkey2: Int32,
                                     convertHotkey: Int32,
                                     emojiEnabled: Int32,
                                     emojiModifiers: Int32,
                                     emojiKeyCode: Int32,
                                     tempOffSpellingEnabled: Int32,
                                     tempOffEngineEnabled: Int32,
                                     pauseKeyEnabled: Int32,
                                     pauseKeyCode: Int32,
                                     currentLanguage: Int32) -> PHTVModifierTransitionResultBox {
        let transition = PHTVHotkeyService.modifierReleaseTransition(
            restoreOnEscape: restoreOnEscape,
            restoreModifierPressed: PHTVModifierRuntimeStateService.restoreModifierPressedValue(),
            keyPressedWithRestoreModifier: PHTVModifierRuntimeStateService.keyPressedWithRestoreModifierValue(),
            customEscapeKey: customEscapeKey,
            oldFlags: oldFlags,
            newFlags: newFlags,
            shortcutFlags: shortcutFlags ?? oldFlags,
            switchHotkey: switchHotkey,
            switchHotkey2: switchHotkey2,
            convertHotkey: convertHotkey,
            emojiEnabled: emojiEnabled,
            emojiModifiers: emojiModifiers,
            emojiKeyCode: emojiKeyCode,
            keyPressedWhileSwitchModifiersHeld: PHTVModifierRuntimeStateService.keyPressedWhileSwitchModifiersHeldValue(),
            keyPressedWhileEmojiModifiersHeld: PHTVModifierRuntimeStateService.keyPressedWhileEmojiModifiersHeldValue(),
            hasJustUsedHotkey: PHTVModifierRuntimeStateService.hasJustUsedHotKeyValue(),
            tempOffSpellingEnabled: tempOffSpellingEnabled,
            tempOffEngineEnabled: tempOffEngineEnabled,
            pauseKeyEnabled: pauseKeyEnabled,
            pauseKeyCode: pauseKeyCode,
            pausePressed: PHTVModifierRuntimeStateService.pausePressedValue(),
            currentLanguage: currentLanguage,
            savedLanguage: PHTVModifierRuntimeStateService.savedLanguageValue()
        )

        PHTVModifierRuntimeStateService.setRestoreModifierPressedValue(transition.restoreModifierPressed)
        PHTVModifierRuntimeStateService.setKeyPressedWithRestoreModifierValue(transition.keyPressedWithRestoreModifier)
        PHTVModifierRuntimeStateService.setSavedLanguageValue(transition.savedLanguage)
        PHTVModifierRuntimeStateService.setPausePressedValue(transition.pausePressed)
        PHTVModifierRuntimeStateService.setLastFlagsValue(transition.lastFlags)
        PHTVModifierRuntimeStateService.setKeyPressedWhileSwitchModifiersHeldValue(transition.keyPressedWhileSwitchModifiersHeld)
        PHTVModifierRuntimeStateService.setKeyPressedWhileEmojiModifiersHeldValue(transition.keyPressedWhileEmojiModifiersHeld)

        var releaseAction = transition.releaseAction
        let pressedKey = PHTVModifierRuntimeStateService.singleModifierSwitchPressedKeyValue()
        if pressedKey != 0 && keyCode == pressedKey {
            if !PHTVModifierRuntimeStateService.keyPressedWhileSingleModifierHeldValue() {
                releaseAction = PHTVModifierReleaseAction.switchLanguage.rawValue
            }
            PHTVModifierRuntimeStateService.setSingleModifierSwitchPressedKeyValue(0)
            PHTVModifierRuntimeStateService.setKeyPressedWhileSingleModifierHeldValue(false)
        }

        return PHTVModifierTransitionResultBox(
            shouldAttemptRestore: transition.shouldAttemptRestore,
            releaseAction: releaseAction,
            shouldUpdateLanguage: transition.shouldUpdateLanguage,
            language: transition.language
        )
    }

    @objc(processKeyDownHotkeyAndApplyStateForKeyCode:currentFlags:switchHotkey:switchHotkey2:convertHotkey:emojiEnabled:emojiModifiers:emojiHotkeyKeyCode:)
    class func processKeyDownHotkeyAndApplyState(forKeyCode keyCode: UInt16,
                                                 currentFlags: UInt64,
                                                 switchHotkey: Int32,
                                                 switchHotkey2: Int32,
                                                 convertHotkey: Int32,
                                                 emojiEnabled: Int32,
                                                 emojiModifiers: Int32,
                                                 emojiHotkeyKeyCode: Int32) -> Int32 {
        let evaluation = PHTVHotkeyService.processKeyDownHotkey(
            withKeyCode: keyCode,
            lastFlags: PHTVModifierRuntimeStateService.lastFlagsValue(),
            currentFlags: currentFlags,
            switchHotkey: switchHotkey,
            switchHotkey2: switchHotkey2,
            convertHotkey: convertHotkey,
            emojiEnabled: emojiEnabled,
            emojiModifiers: emojiModifiers,
            emojiHotkeyKeyCode: emojiHotkeyKeyCode
        )

        PHTVModifierRuntimeStateService.setLastFlagsValue(evaluation.lastFlags)
        PHTVModifierRuntimeStateService.setHasJustUsedHotKeyValue(evaluation.hasJustUsedHotKey)
        return evaluation.action
    }

    @objc(applyKeyDownModifierTrackingForFlags:restoreOnEscape:customEscapeKey:switchHotkey:switchHotkey2:convertHotkey:emojiEnabled:emojiModifiers:emojiHotkeyKeyCode:)
    class func applyKeyDownModifierTracking(forFlags flags: UInt64,
                                            restoreOnEscape: Int32,
                                            customEscapeKey: Int32,
                                            switchHotkey: Int32,
                                            switchHotkey2: Int32,
                                            convertHotkey: Int32,
                                            emojiEnabled: Int32,
                                            emojiModifiers: Int32,
                                            emojiHotkeyKeyCode: Int32) {
        let tracking = PHTVHotkeyService.keyDownModifierTracking(
            forFlags: flags,
            restoreOnEscape: restoreOnEscape,
            customEscapeKey: customEscapeKey,
            restoreModifierPressed: PHTVModifierRuntimeStateService.restoreModifierPressedValue(),
            keyPressedWithRestoreModifier: PHTVModifierRuntimeStateService.keyPressedWithRestoreModifierValue(),
            switchHotkey: switchHotkey,
            switchHotkey2: switchHotkey2,
            convertHotkey: convertHotkey,
            keyPressedWhileSwitchModifiersHeld: PHTVModifierRuntimeStateService.keyPressedWhileSwitchModifiersHeldValue(),
            emojiEnabled: emojiEnabled,
            emojiModifiers: emojiModifiers,
            emojiHotkeyKeyCode: emojiHotkeyKeyCode,
            keyPressedWhileEmojiModifiersHeld: PHTVModifierRuntimeStateService.keyPressedWhileEmojiModifiersHeldValue()
        )

        PHTVModifierRuntimeStateService.setKeyPressedWithRestoreModifierValue(tracking.keyPressedWithRestoreModifier)
        PHTVModifierRuntimeStateService.setKeyPressedWhileSwitchModifiersHeldValue(tracking.keyPressedWhileSwitchModifiersHeld)
        PHTVModifierRuntimeStateService.setKeyPressedWhileEmojiModifiersHeldValue(tracking.keyPressedWhileEmojiModifiersHeld)

        if PHTVModifierRuntimeStateService.singleModifierSwitchPressedKeyValue() != 0 {
            PHTVModifierRuntimeStateService.setKeyPressedWhileSingleModifierHeldValue(true)
        }
    }

    /// Whether this key can be the first one of a sentence, and nobody has
    /// looked yet since the cursor moved.
    static func shouldPrimeUppercaseOnKeyDown(
        withFlags flags: UInt64, keyCode: UInt16, keyCharacter: UInt16, isNavigationKey: Bool
    ) -> Bool {
        let transition = PHTVHotkeyService.uppercasePrimeTransition(
            forPending: PHTVModifierRuntimeStateService.pendingUppercasePrimeCheckValue(),
            flags: flags, keyCode: keyCode, keyCharacter: keyCharacter, isNavigationKey: isNavigationKey)
        PHTVModifierRuntimeStateService.setPendingUppercasePrimeCheckValue(transition.pending)
        return transition.shouldAttemptPrime
    }

    @objc(hasOtherControlKeyWithFlags:)
    class func hasOtherControlKey(withFlags flags: UInt64) -> Bool {
        let eventFlags = CGEventFlags(rawValue: flags)
        return eventFlags.contains(.maskCommand) ||
               eventFlags.contains(.maskControl) ||
               eventFlags.contains(.maskAlternate) ||
               eventFlags.contains(.maskSecondaryFn) ||
               eventFlags.contains(.maskNumericPad) ||
               eventFlags.contains(.maskHelp)
    }
}

@objcMembers
final class PHTVModifierRuntimeStateService: NSObject {
    private struct ModifierRuntimeState {
        var pendingUppercasePrimeCheck = true
        var lastFlags: UInt64 = 0
        var hasJustUsedHotKey = false
        var pausePressed = false
        var savedLanguage: Int32 = 1
        var restoreModifierPressed = false
        var keyPressedWithRestoreModifier = false
        var keyPressedWhileSwitchModifiersHeld = false
        var keyPressedWhileEmojiModifiersHeld = false
        var singleModifierSwitchPressedKey: UInt16 = 0
        var keyPressedWhileSingleModifierHeld = false
    }

    private final class ModifierRuntimeStateBox: @unchecked Sendable {
        private let lock = NSLock()
        private var state = ModifierRuntimeState()

        func withLock<T>(_ body: (inout ModifierRuntimeState) -> T) -> T {
            lock.lock()
            defer { lock.unlock() }
            return body(&state)
        }
    }

    private static let runtimeState = ModifierRuntimeStateBox()

    @objc(resetTransientHotkeyStateWithSavedLanguage:)
    class func resetTransientHotkeyState(savedLanguage: Int32) {
        runtimeState.withLock { state in
            state.pendingUppercasePrimeCheck = true
            state.lastFlags = 0
            state.hasJustUsedHotKey = false
            state.pausePressed = false
            state.savedLanguage = savedLanguage
            state.restoreModifierPressed = false
            state.keyPressedWithRestoreModifier = false
            state.keyPressedWhileSwitchModifiersHeld = false
            state.keyPressedWhileEmojiModifiersHeld = false
            state.singleModifierSwitchPressedKey = 0
            state.keyPressedWhileSingleModifierHeld = false
        }
    }

    /// - Parameter keepsModifiers: a key that is down now was pressed before the
    ///   word began, and its release is still to come.
    static func startNewSession(pendingUppercasePrimeCheck: Bool, keepsModifiers: Bool) {
        runtimeState.withLock { state in
            state.pendingUppercasePrimeCheck = pendingUppercasePrimeCheck
            guard !keepsModifiers else { return }
            state.lastFlags = 0
            state.hasJustUsedHotKey = false
        }
    }

    @objc class func pendingUppercasePrimeCheckValue() -> Bool {
        runtimeState.withLock { state in
            state.pendingUppercasePrimeCheck
        }
    }

    @objc(setPendingUppercasePrimeCheckValue:)
    class func setPendingUppercasePrimeCheckValue(_ value: Bool) {
        runtimeState.withLock { state in
            state.pendingUppercasePrimeCheck = value
        }
    }

    @objc class func lastFlagsValue() -> UInt64 {
        runtimeState.withLock { state in
            state.lastFlags
        }
    }

    @objc(setLastFlagsValue:)
    class func setLastFlagsValue(_ value: UInt64) {
        runtimeState.withLock { state in
            state.lastFlags = value
        }
    }

    @objc class func hasJustUsedHotKeyValue() -> Bool {
        runtimeState.withLock { state in
            state.hasJustUsedHotKey
        }
    }

    @objc(setHasJustUsedHotKeyValue:)
    class func setHasJustUsedHotKeyValue(_ value: Bool) {
        runtimeState.withLock { state in
            state.hasJustUsedHotKey = value
        }
    }

    @objc class func pausePressedValue() -> Bool {
        runtimeState.withLock { state in
            state.pausePressed
        }
    }

    @objc(setPausePressedValue:)
    class func setPausePressedValue(_ value: Bool) {
        runtimeState.withLock { state in
            state.pausePressed = value
        }
    }

    @objc class func savedLanguageValue() -> Int32 {
        runtimeState.withLock { state in
            state.savedLanguage
        }
    }

    @objc(setSavedLanguageValue:)
    class func setSavedLanguageValue(_ value: Int32) {
        runtimeState.withLock { state in
            state.savedLanguage = value
        }
    }

    @objc class func restoreModifierPressedValue() -> Bool {
        runtimeState.withLock { state in
            state.restoreModifierPressed
        }
    }

    @objc(setRestoreModifierPressedValue:)
    class func setRestoreModifierPressedValue(_ value: Bool) {
        runtimeState.withLock { state in
            state.restoreModifierPressed = value
        }
    }

    @objc class func keyPressedWithRestoreModifierValue() -> Bool {
        runtimeState.withLock { state in
            state.keyPressedWithRestoreModifier
        }
    }

    @objc(setKeyPressedWithRestoreModifierValue:)
    class func setKeyPressedWithRestoreModifierValue(_ value: Bool) {
        runtimeState.withLock { state in
            state.keyPressedWithRestoreModifier = value
        }
    }

    @objc class func keyPressedWhileSwitchModifiersHeldValue() -> Bool {
        runtimeState.withLock { state in
            state.keyPressedWhileSwitchModifiersHeld
        }
    }

    @objc(setKeyPressedWhileSwitchModifiersHeldValue:)
    class func setKeyPressedWhileSwitchModifiersHeldValue(_ value: Bool) {
        runtimeState.withLock { state in
            state.keyPressedWhileSwitchModifiersHeld = value
        }
    }

    @objc class func keyPressedWhileEmojiModifiersHeldValue() -> Bool {
        runtimeState.withLock { state in
            state.keyPressedWhileEmojiModifiersHeld
        }
    }

    @objc(setKeyPressedWhileEmojiModifiersHeldValue:)
    class func setKeyPressedWhileEmojiModifiersHeldValue(_ value: Bool) {
        runtimeState.withLock { state in
            state.keyPressedWhileEmojiModifiersHeld = value
        }
    }

    @objc class func singleModifierSwitchPressedKeyValue() -> UInt16 {
        runtimeState.withLock { state in
            state.singleModifierSwitchPressedKey
        }
    }

    @objc(setSingleModifierSwitchPressedKeyValue:)
    class func setSingleModifierSwitchPressedKeyValue(_ value: UInt16) {
        runtimeState.withLock { state in
            state.singleModifierSwitchPressedKey = value
        }
    }

    @objc class func keyPressedWhileSingleModifierHeldValue() -> Bool {
        runtimeState.withLock { state in
            state.keyPressedWhileSingleModifierHeld
        }
    }

    @objc(setKeyPressedWhileSingleModifierHeldValue:)
    class func setKeyPressedWhileSingleModifierHeldValue(_ value: Bool) {
        runtimeState.withLock { state in
            state.keyPressedWhileSingleModifierHeld = value
        }
    }
}
