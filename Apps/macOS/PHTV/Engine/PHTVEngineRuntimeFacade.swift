//
//  PHTVEngineRuntimeFacade.swift
//  PHTV
//
//  The settings in use while typing, and what the engine made of the last key.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import os

/// The settings the engine and the event tap work with. The app writes them on
/// the main thread; whoever handles a key reads all of them at once, so a key
/// never sees half of a change.
///
/// Switches are 0 or 1.
struct PHTVRuntimeSettings: Sendable {
    // MARK: Typing
    /// A `VKeyInputType`.
    var inputType: Int32 = 0
    /// An index of `vnCodeTable`.
    var codeTable: Int32 = 0
    /// 0 for English, 1 for Vietnamese.
    var language: Int32 = 1
    var isEnglishLanguageLocked = false
    var checkSpelling: Int32 = Defaults.checkSpelling ? 1 : 0
    var useModernOrthography: Int32 = 1
    var quickTelex: Int32 = 0
    var freeMark: Int32 = 0
    var quickStartConsonant: Int32 = 0
    var quickEndConsonant: Int32 = 0
    var allowConsonantZFWJ: Int32 = 1
    var customConsonants = PHTVCustomConsonants.defaults
    fileprivate var allCustomConsonantRows = PHTVCustomConsonants.rows(PHTVCustomConsonants.defaults)
    fileprivate var allConsonantSpellingRows = PHTVCustomConsonants.spellingRows(PHTVCustomConsonants.defaults)

    // MARK: Foreign words
    var autoRestoreEnglishWord: Int32 = Defaults.autoRestoreEnglishWord ? 1 : 0
    /// An `AutoRestoreEnglishMode`.
    var autoRestoreEnglishWordMode = Int32(Defaults.autoRestoreEnglishWordMode.rawValue)
    var restoreIfWrongSpelling: Int32 = Defaults.restoreIfWrongSpelling ? 1 : 0

    // MARK: Capitals
    var upperCaseFirstChar: Int32 = 0
    /// A `PHTVUpperCaseExclusion`.
    var upperCaseExcludeScope: Int32 = 0
    /// macOS writes ". " for two spaces, so a sentence ends there.
    var doubleSpacePeriod: Int32 = 0

    // MARK: Shortcuts
    var useMacro: Int32 = 1
    var useMacroInEnglishMode: Int32 = 0
    var autoCapsMacro: Int32 = 0
    fileprivate var macroExcludedBundleIDs: Set<String> = []
    fileprivate var macroExcludedForCurrentTarget = false
    /// The app expands the Text Replacements of macOS itself, so their
    /// letters must reach it as typed.
    var nativeSystemTextReplacementMode: Int32 = 0

    // MARK: Keys with a function
    var switchKeyStatus = Int32(Defaults.defaultSwitchKeyStatus)
    var switchKey2Status: Int32 = 0
    var singleModifierSwitchKeys: Int32 = 0
    var restoreOnEscape: Int32 = 1
    var customEscapeKey: Int32 = 0
    var pauseKeyEnabled: Int32 = 0
    var pauseKey = Int32(KEY_LEFT_OPTION)
    var tempOffSpelling: Int32 = 0
    var tempOffEngine: Int32 = 0
    var enableEmojiHotkey: Int32 = 1
    var emojiHotkeyModifiers: Int32 = 1 << 20
    var emojiHotkeyKeyCode = Int32(KEY_E)

    // MARK: Apps
    var otherLanguage: Int32 = 1
    var useSmartSwitchKey: Int32 = 1
    var rememberCode: Int32 = 1
    var fixRecommendBrowser: Int32 = Defaults.fixRecommendBrowser ? 1 : 0
    var sendKeyStepByStep: Int32 = 0
    var performLayoutCompat: Int32 = 0
    var showIconOnDock: Int32 = 0

    // MARK: What follows from them

    var usesMacros: Bool { useMacro != 0 && !macroExcludedForCurrentTarget }
    var expandsMacrosInEnglish: Bool { usesMacros && useMacroInEnglishMode != 0 }
    var restoresEnglish: Bool { autoRestoreEnglishWord != 0 }
    var restoresOnlyEnglish: Bool { autoRestoreEnglishWordMode == Int32(AutoRestoreEnglishMode.englishOnly.rawValue) }
    var capitalizesVietnamese: Bool {
        upperCaseFirstChar != 0 && !PHTVUpperCaseExclusion.isExcluded(runtimeValue: upperCaseExcludeScope, typingVietnamese: true)
    }

    /// The consonants the user added to those a word begins with.
    var customConsonantRows: [[UInt16]] { allowConsonantZFWJ != 0 ? allCustomConsonantRows : [] }
    /// Everything a word may begin with, the longest first.
    var consonantSpellingRows: [[UInt16]] { allowConsonantZFWJ != 0 ? allConsonantSpellingRows : PHTVCustomConsonants.standardRows }
}

/// Reads and changes the settings in use, from any thread.
enum PHTVEngineRuntimeFacade {
    private static let store = OSAllocatedUnfairLock(initialState: PHTVRuntimeSettings())

    /// All settings of this moment.
    static var settings: PHTVRuntimeSettings { store.withLock { $0 } }

    // MARK: - Typing

    static func currentInputType() -> Int32 { store.withLock { $0.inputType } }
    static func setCurrentInputType(_ value: Int32) { store.withLock { $0.inputType = value } }
    static func currentCodeTable() -> Int32 { store.withLock { $0.codeTable } }
    static func setCurrentCodeTable(_ value: Int32) { store.withLock { $0.codeTable = value } }

    static func currentLanguage() -> Int32 { store.withLock { $0.language } }
    static func setCurrentLanguage(_ value: Int32) {
        store.withLock {
            $0.language = PHTVLanguageLockPolicy.resolvedLanguage(requestedLanguage: value, isEnglishLocked: $0.isEnglishLanguageLocked)
        }
    }
    static func isEnglishLanguageLocked() -> Bool { store.withLock { $0.isEnglishLanguageLocked } }
    static func setEnglishLanguageLocked(_ isLocked: Bool) {
        store.withLock {
            $0.isEnglishLanguageLocked = isLocked
            if isLocked { $0.language = 0 }
        }
    }

    static func checkSpelling() -> Int32 { store.withLock { $0.checkSpelling } }
    static func setCheckSpelling(_ value: Int32) { store.withLock { $0.checkSpelling = value } }
    static func useModernOrthography() -> Int32 { store.withLock { $0.useModernOrthography } }
    static func setUseModernOrthography(_ value: Int32) { store.withLock { $0.useModernOrthography = value } }
    static func quickTelex() -> Int32 { store.withLock { $0.quickTelex } }
    static func setQuickTelex(_ value: Int32) { store.withLock { $0.quickTelex = value } }
    static func freeMark() -> Int32 { store.withLock { $0.freeMark } }
    static func setFreeMark(_ value: Int32) { store.withLock { $0.freeMark = value } }
    static func quickStartConsonant() -> Int32 { store.withLock { $0.quickStartConsonant } }
    static func setQuickStartConsonant(_ value: Int32) { store.withLock { $0.quickStartConsonant = value } }
    static func quickEndConsonant() -> Int32 { store.withLock { $0.quickEndConsonant } }
    static func setQuickEndConsonant(_ value: Int32) { store.withLock { $0.quickEndConsonant = value } }

    static func allowConsonantZFWJ() -> Int32 { store.withLock { $0.allowConsonantZFWJ } }
    static func setAllowConsonantZFWJ(_ value: Int32) { store.withLock { $0.allowConsonantZFWJ = value } }
    static func customConsonants() -> [String] { store.withLock { $0.customConsonants } }
    static func setCustomConsonants(_ values: [String]) {
        let consonants = PHTVCustomConsonants.normalized(values)
        let rows = PHTVCustomConsonants.rows(consonants), spellingRows = PHTVCustomConsonants.spellingRows(consonants)
        store.withLock {
            $0.customConsonants = consonants
            $0.allCustomConsonantRows = rows
            $0.allConsonantSpellingRows = spellingRows
        }
    }

    // MARK: - Foreign words

    static func autoRestoreEnglishWord() -> Int32 { store.withLock { $0.autoRestoreEnglishWord } }
    static func setAutoRestoreEnglishWord(_ value: Int32) { store.withLock { $0.autoRestoreEnglishWord = value } }
    static func autoRestoreEnglishWordMode() -> Int32 { store.withLock { $0.autoRestoreEnglishWordMode } }
    static func setAutoRestoreEnglishWordMode(_ value: Int32) { store.withLock { $0.autoRestoreEnglishWordMode = value } }
    static func restoreIfWrongSpelling() -> Int32 { store.withLock { $0.restoreIfWrongSpelling } }
    static func setRestoreIfWrongSpelling(_ value: Int32) { store.withLock { $0.restoreIfWrongSpelling = value } }

    // MARK: - Capitals

    static func upperCaseFirstChar() -> Int32 { store.withLock { $0.upperCaseFirstChar } }
    static func setUpperCaseFirstChar(_ value: Int32) { store.withLock { $0.upperCaseFirstChar = value } }
    static func setUpperCaseExcludeScope(_ value: Int32) { store.withLock { $0.upperCaseExcludeScope = value } }
    static func doubleSpacePeriod() -> Int32 { store.withLock { $0.doubleSpacePeriod } }
    static func setDoubleSpacePeriod(_ value: Int32) { store.withLock { $0.doubleSpacePeriod = value } }

    // MARK: - Shortcuts

    static func useMacro() -> Int32 { store.withLock { $0.useMacro } }
    static func setUseMacro(_ value: Int32) { store.withLock { $0.useMacro = value } }
    static func useMacroInEnglishMode() -> Int32 { store.withLock { $0.useMacroInEnglishMode } }
    static func setUseMacroInEnglishMode(_ value: Int32) { store.withLock { $0.useMacroInEnglishMode = value } }
    static func autoCapsMacro() -> Int32 { store.withLock { $0.autoCapsMacro } }
    static func setAutoCapsMacro(_ value: Int32) { store.withLock { $0.autoCapsMacro = value } }
    static func setNativeSystemTextReplacementMode(_ isOn: Bool) { store.withLock { $0.nativeSystemTextReplacementMode = isOn ? 1 : 0 } }

    /// Apps in which shortcuts are off.
    static func setMacroExcludedBundleIDs(_ bundleIDs: [String]) {
        let bundleIDs = Set(bundleIDs.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
        store.withLock { $0.macroExcludedBundleIDs = bundleIDs }
    }

    /// The app that gets the next key. Only compares names: no disk, no
    /// Accessibility.
    static func configureMacroTarget(bundleIdentifier: String?) {
        let changed = store.withLock { settings in
            let isExcluded = bundleIdentifier.map { settings.macroExcludedBundleIDs.contains($0.lowercased()) } ?? false
            defer { settings.macroExcludedForCurrentTarget = isExcluded }
            return isExcluded != settings.macroExcludedForCurrentTarget
        }
        // Half a shortcut must not follow the user into the other app.
        if changed { engineHandleEvent(.mouse, .mouseDown, 0, 0, 0) }
    }

    // MARK: - Keys with a function

    static func switchKeyStatus() -> Int32 { store.withLock { $0.switchKeyStatus } }
    static func setSwitchKeyStatus(_ value: Int32) { store.withLock { $0.switchKeyStatus = value } }
    static func switchKey2Status() -> Int32 { store.withLock { $0.switchKey2Status } }
    static func setSwitchKey2Status(_ value: Int32) { store.withLock { $0.switchKey2Status = value } }
    static func singleModifierSwitchKeys() -> Int32 { store.withLock { $0.singleModifierSwitchKeys } }
    static func setSingleModifierSwitchKeys(_ value: Int32) { store.withLock { $0.singleModifierSwitchKeys = value } }
    static func restoreOnEscape() -> Int32 { store.withLock { $0.restoreOnEscape } }
    static func setRestoreOnEscape(_ value: Int32) { store.withLock { $0.restoreOnEscape = value } }
    static func customEscapeKey() -> Int32 { store.withLock { $0.customEscapeKey } }
    static func setCustomEscapeKey(_ value: Int32) { store.withLock { $0.customEscapeKey = value } }
    static func pauseKeyEnabled() -> Int32 { store.withLock { $0.pauseKeyEnabled } }
    static func setPauseKeyEnabled(_ value: Int32) { store.withLock { $0.pauseKeyEnabled = value } }
    static func pauseKey() -> Int32 { store.withLock { $0.pauseKey } }
    static func setPauseKey(_ value: Int32) { store.withLock { $0.pauseKey = value } }
    static func setTempOffSpelling(_ value: Int32) { store.withLock { $0.tempOffSpelling = value } }
    static func setTempOffEngine(_ value: Int32) { store.withLock { $0.tempOffEngine = value } }
    static func enableEmojiHotkey() -> Int32 { store.withLock { $0.enableEmojiHotkey } }
    static func emojiHotkeyModifiers() -> Int32 { store.withLock { $0.emojiHotkeyModifiers } }
    static func emojiHotkeyKeyCode() -> Int32 { store.withLock { $0.emojiHotkeyKeyCode } }
    static func setEmojiHotkeySettings(_ isEnabled: Int32, _ modifiers: Int32, _ keyCode: Int32) {
        store.withLock {
            $0.enableEmojiHotkey = isEnabled
            $0.emojiHotkeyModifiers = modifiers
            $0.emojiHotkeyKeyCode = keyCode
        }
    }

    // MARK: - Apps

    static func otherLanguageMode() -> Int32 { store.withLock { $0.otherLanguage } }
    static func setOtherLanguageMode(_ value: Int32) { store.withLock { $0.otherLanguage = value } }
    static func isSmartSwitchKeyEnabled() -> Bool { store.withLock { $0.useSmartSwitchKey != 0 } }
    static func setSmartSwitchKeyEnabled(_ isOn: Bool) { store.withLock { $0.useSmartSwitchKey = isOn ? 1 : 0 } }
    static func rememberCode() -> Int32 { store.withLock { $0.rememberCode } }
    static func setRememberCode(_ value: Int32) { store.withLock { $0.rememberCode = value } }
    static func fixRecommendBrowser() -> Int32 { store.withLock { $0.fixRecommendBrowser } }
    static func setFixRecommendBrowser(_ value: Int32) { store.withLock { $0.fixRecommendBrowser = value } }
    static func isSendKeyStepByStepEnabled() -> Bool { store.withLock { $0.sendKeyStepByStep != 0 } }
    static func setSendKeyStepByStepEnabled(_ isOn: Bool) { store.withLock { $0.sendKeyStepByStep = isOn ? 1 : 0 } }
    static func performLayoutCompat() -> Int32 { store.withLock { $0.performLayoutCompat } }
    static func setPerformLayoutCompat(_ value: Int32) { store.withLock { $0.performLayoutCompat = value } }
    static func showIconOnDock() -> Int32 { store.withLock { $0.showIconOnDock } }
    static func setShowIconOnDock(_ isVisible: Bool) { store.withLock { $0.showIconOnDock = isVisible ? 1 : 0 } }
}
