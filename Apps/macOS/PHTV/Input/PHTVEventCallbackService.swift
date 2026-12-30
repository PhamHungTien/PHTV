//
//  PHTVEventCallbackService.swift
//  PHTV
//
//  What happens to every key: shortcuts of PHTV first, then the engine, and the
//  app gets either the key itself or what the engine made of it.
//
//  Made from OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import CoreGraphics
import Darwin
import Foundation
import os

/// Runs on the thread of the event tap. The key waits here before it reaches
/// the app, so nothing may take long: most keys pass without a question to
/// macOS or to another app.
enum PHTVEventCallbackService {
    /// Quartz owns the event. Returning it must not add a retain.
    typealias Answer = Unmanaged<CGEvent>?

    static func handle(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, refcon: UnsafeMutableRawPointer?) -> Answer {
        let start = mach_absolute_time()
        if type == .keyDown { PHTVEventTapWatchdogService.noteMainTapKeyDown(timestamp: event.timestamp) }
        let answer = autoreleasepool { answer(to: event, type: type, proxy: proxy) }
        PHTVCallbackLatencyMonitor.record(startedAt: start, type: type)
        return answer
    }

    // MARK: - Every event

    private static func answer(to event: CGEvent, type: CGEventType, proxy: CGEventTapProxy) -> Answer {
        let pass = Unmanaged.passUnretained(event)
        // Without the permission nothing may be held back.
        if PHTVEventTapService.hasPermissionLost() { return pass }
        // PHTV typed this itself.
        if event.getIntegerValueField(.eventSourceUserData) == EventSourceMarker.phtv { return pass }
        // A correction may still be on its way.
        if type == .keyDown {
            let wait = PHTVCliRuntimeStateService.remainingBlockMicroseconds(forNowMachTime: mach_absolute_time())
            if wait > 0 { usleep(PHTVTimingService.clampToUseconds(wait)) }
        }
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            PHTVEventTapService.handleEventTapDisabled(type)
            return pass
        }
        if PHTVKeyboardCleaningService.shouldBlockKeyboardEvent(type: type) { return nil }
        _ = PHTVEventTapHealthService.checkAndRecover(forEventType: type)

        // The app comes before the settings: shortcuts can be off in it.
        let pid = pid_t(event.getIntegerValueField(.eventTargetUnixProcessID))
        let bundleId = (pid > 0 ? PHTVAppContextService.bundleId(fromPID: pid, skipAccessibility: true) : nil)
            ?? PHTVAppContextService.currentFrontmostBundleId()
        PHTVEngineRuntimeFacade.configureMacroTarget(bundleIdentifier: bundleId)
        var key = Key(event: event, type: type, proxy: proxy, pid: pid, bundleId: bundleId, settings: PHTVEngineRuntimeFacade.settings)
        if key.isVietnamese { PHTVEnglishCapitals.reset() }
        PHTVSpotlightDetectionService.handleSpotlightCacheInvalidation(type, keycode: key.code, flags: key.flags)

        switch type {
        case .keyDown:
            return keyDown(&key)
        case .keyUp:
            if key.isPauseHeld { event.flags = key.flagsWithoutPauseKey }
            return pass
        case .flagsChanged:
            return modifierChanged(key)
        default:
            return pass
        }
    }

    /// One event and what it takes to answer it.
    private struct Key {
        let event: CGEvent
        let proxy: CGEventTapProxy
        let pid: pid_t
        /// The app the event names, or the one in front.
        let bundleId: String?
        /// One view of the settings for the whole event.
        let settings: PHTVRuntimeSettings
        let app: PHTVCompatibilityProfile
        /// Its place on a US keyboard, which is what the engine knows.
        var code: CGKeyCode
        var flags: CGEventFlags

        init(event: CGEvent, type: CGEventType, proxy: CGEventTapProxy, pid: pid_t, bundleId: String?, settings: PHTVRuntimeSettings) {
            self.event = event
            self.proxy = proxy
            self.pid = pid
            self.bundleId = bundleId
            self.settings = settings
            app = PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
            code = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
            flags = event.flags
        }

        var pass: Answer { Unmanaged.passUnretained(event) }
        var isVietnamese: Bool { settings.language != 0 }
        /// Some apps answer Accessibility late, or not while they are busy.
        var skipsAccessibility: Bool { app.prefersLowLatencyEventContext }
        var hasOtherModifier: Bool { PHTVEventContextBridgeService.hasOtherControlKey(withFlags: flags.rawValue) }
        /// Command and Control make it a command for the app, no text.
        var isCommand: Bool { flags.contains(.maskCommand) || flags.contains(.maskControl) }
        var isReturn: Bool { code == KEY_RETURN || code == KEY_ENTER }
        var isShifted: Bool { PHTVPressedKey.isShifted(code, flags: flags) }
        var pressed: PHTVPressedKey { PHTVPressedKey(event, engineCode: code, flags: flags) }

        /// Capitals at the beginning of a sentence can be off in an app for one
        /// of the two languages (issue #152).
        var isUppercaseExcluded: Bool {
            PHTVUpperCaseExclusion.isExcluded(runtimeValue: settings.upperCaseExcludeScope, typingVietnamese: isVietnamese)
        }

        var isPauseHeld: Bool {
            PHTVModifierRuntimeStateService.pausePressedValue()
                && PHTVHotkeyService.shouldStripPauseModifier(withFlags: flags.rawValue, pauseKeyCode: settings.pauseKey)
        }
        var flagsWithoutPauseKey: CGEventFlags {
            CGEventFlags(rawValue: PHTVHotkeyService.stripPauseModifier(forFlags: flags.rawValue, pauseKeyCode: settings.pauseKey))
        }
    }

    // MARK: - The app that gets the keys

    private struct KeyTarget {
        var current: pid_t = 0
        var previous: pid_t = 0
        var changedAt: UInt64 = 0
    }

    private static let keyTarget = OSAllocatedUnfairLock(initialState: KeyTarget())

    /// The process that got the last key.
    static var keyTargetPID: pid_t { keyTarget.withLock { $0.current } }

    /// Another process gets the keys than before. Whatever brought it to the
    /// front, the word typed in the last one is not next to its cursor. Should
    /// one text field ever report two processes in turn, words stay whole.
    static func keysGoElsewhere(_ target: pid_t, now: UInt64 = mach_absolute_time()) -> Bool {
        guard target > 0 else { return false }
        return keyTarget.withLock { state in
            guard target != state.current else { return false }
            let alternates = target == state.previous
                && PHTVTimingService.elapsedMs(from: state.changedAt, to: now) < 1000
            let isElsewhere = state.current > 0 && !alternates
            state = KeyTarget(current: target, previous: state.current, changedAt: now)
            return isElsewhere
        }
    }

    /// Finds out where the key goes and has everything sent there. Asks
    /// Accessibility, so only for a key that changes the text before it.
    private static func prepareTarget(of key: Key) -> PHTVKeyTarget {
        let target = PHTVAppContextService.keyTarget(eventBundleId: key.bundleId, skipAccessibility: key.skipsAccessibility)
        PHTVKeyEventSenderService.use(target, for: key.event, proxy: key.proxy)
        return target
    }

    // MARK: - A key goes down

    private static func keyDown(_ key: inout Key) -> Answer {
        let settings = key.settings
        // While the pause key is held it must not change what is typed. Real
        // shortcuts keep it.
        if key.isPauseHeld { key.event.flags = key.flagsWithoutPauseKey }
        if settings.performLayoutCompat != 0 {
            key.code = PHTVHotkeyService.convertEventToKeyboardLayoutCompatKeyCode(key.event, fallback: key.code)
        }
        let convertHotkey = PHTVConvertToolHotkeyService.currentHotkey()
        if isShortcutOfPHTV(key, convertHotkey: convertHotkey) { return nil }

        let isElsewhere = keysGoElsewhere(key.pid)
        let isInjectedText = PHTVInjectedTextService.isInjectedText(key.event)
        let focus = PHTVTextFocusSessionService.transition(
            bundleId: key.bundleId, pid: key.pid, skipAccessibility: key.skipsAccessibility)
        if focus.reset || isElsewhere || isInjectedText {
            PHTVEnglishCapitals.reset()
            PHTVEngineSessionService.requestNewSessionInternal(allowUppercasePrime: false, preserveModifierState: true)
        }
        let isText = !focus.bypass && !isInjectedText
        let beginsSentence = isText && key.settings.upperCaseFirstChar != 0 && !key.isUppercaseExcluded && beginsSentence(with: key)

        PHTVEventContextBridgeService.applyKeyDownModifierTracking(
            forFlags: key.flags.rawValue,
            restoreOnEscape: settings.restoreOnEscape,
            customEscapeKey: settings.customEscapeKey,
            switchHotkey: settings.switchKeyStatus,
            switchHotkey2: settings.switchKey2Status,
            convertHotkey: convertHotkey,
            emojiEnabled: settings.enableEmojiHotkey,
            emojiModifiers: settings.emojiHotkeyModifiers,
            emojiHotkeyKeyCode: settings.emojiHotkeyKeyCode)

        guard isText else { return key.pass }
        guard key.isVietnamese else { return typeEnglish(&key, beginsSentence: beginsSentence) }
        if beginsSentence { enginePrimeUpperCaseFirstChar() }

        // Another keyboard than ABC is on, and Vietnamese is not wanted there.
        if settings.otherLanguage != 0, !PHTVInputSourceLanguageService.shouldAllowVietnameseForOtherLanguageMode() { return key.pass }
        // Two Vietnamese input methods must not compose the same keys.
        if PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod() { return key.pass }
        return typeVietnamese(key)
    }

    /// Switching the language, converting the clipboard, the emoji picker.
    private static func isShortcutOfPHTV(_ key: Key, convertHotkey: Int32) -> Bool {
        let settings = key.settings
        let action = PHTVEventContextBridgeService.processKeyDownHotkeyAndApplyState(
            forKeyCode: key.code,
            currentFlags: key.flags.rawValue,
            switchHotkey: settings.switchKeyStatus,
            switchHotkey2: settings.switchKey2Status,
            convertHotkey: convertHotkey,
            emojiEnabled: settings.enableEmojiHotkey,
            emojiModifiers: settings.emojiHotkeyModifiers,
            emojiHotkeyKeyCode: settings.emojiHotkeyKeyCode)
        guard action != PHTVKeyDownHotkeyAction.none.rawValue else { return false }
        // One press is one action, however long the key stays down.
        if key.event.getIntegerValueField(.keyboardEventAutorepeat) != 0 { return true }
        guard PHTVRuntimeUIBridgeService.handleKeyDownHotkeyActionFromRuntime(action) else { return false }
        PHTVModifierRuntimeStateService.setLastFlagsValue(0)
        PHTVModifierRuntimeStateService.setHasJustUsedHotKeyValue(true)
        return true
    }

    /// Whether the text before the cursor says that a sentence begins. Asked
    /// once after the cursor has moved.
    private static func beginsSentence(with key: Key) -> Bool {
        PHTVEventContextBridgeService.shouldPrimeUppercaseOnKeyDown(
            withFlags: key.flags.rawValue,
            keyCode: key.code,
            keyCharacter: EngineMacroKeyMap.character(for: UInt32(key.code) | (key.isShifted ? EngineBitMask.caps : 0)),
            isNavigationKey: EngineInputClassification.isNavigationKey(key.code)
        ) && !key.skipsAccessibility && PHTVFocusedText.beginsSentence()
    }

    // MARK: - English

    /// Only capitals and shortcuts. Everything else is the business of the app.
    private static func typeEnglish(_ key: inout Key, beginsSentence: Bool) -> Answer {
        let settings = key.settings
        PHTVEnglishCapitals.follow(
            key.event, keyCode: key.code, flags: &key.flags, settings: settings, isExcluded: key.isUppercaseExcluded,
            beginsSentence: beginsSentence)
        guard settings.usesMacros, settings.useMacroInEnglishMode != 0 else { return key.pass }

        // Left over from Vietnamese in another app it would hide a shortcut.
        PHTVEngineRuntimeFacade.setNativeSystemTextReplacementMode(false)
        engineHandleEnglishMode(.keyDown, key.code, key.isShifted, key.hasOtherModifier)
        guard engineHookCode() == EngineSignalCode.replaceMacro, let match = engineMatchedMacro() else { return key.pass }
        PHTVCharacterOutputService.expandShortcut(
            match, deleting: engineHookBackspaceCount(), endingWith: key.pressed, in: prepareTarget(of: key),
            settings: settings, skipAccessibility: key.skipsAccessibility)
        return nil
    }

    // MARK: - Vietnamese

    private static func typeVietnamese(_ key: Key) -> Answer {
        // A command finishes nothing and writes nothing, whatever sign is on
        // the key. Return with it still sends what was typed.
        if key.isCommand, !key.isReturn {
            engineResetInputSession()
            PHTVKeyEventSenderService.forgetLetterLengths()
            return key.pass
        }

        var known: PHTVKeyTarget?
        func target() -> PHTVKeyTarget {
            let target = known ?? prepareTarget(of: key)
            known = target
            return target
        }

        // Here the place has to be known before the engine gets the key.
        // Elsewhere that can wait until there is something to correct.
        let codeTable = key.settings.codeTable
        if key.app.isTerminalApp || key.app.isIDEApp || EngineInputClassification.isDoubleCodeTable(codeTable) {
            if target().app.isCliTarget { PHTVCliRuntimeStateService.updateSpeedFactor(forNowMachTime: mach_absolute_time()) }
        }
        PHTVEngineRuntimeFacade.setNativeSystemTextReplacementMode(
            mayBeTextReplacement(key) && PHTVFocusedPlace.appliesNativeTextReplacements(bundleId: target().bundleId))

        // Some fields only take letters that are one character each.
        let usesUnicode = known.map { PHTVInputStrategyService.usesUnicode(insteadOf: codeTable, in: $0.app) } ?? false
        if usesUnicode { PHTVEngineRuntimeFacade.setCurrentCodeTable(0) }
        defer { if usesUnicode { PHTVEngineRuntimeFacade.setCurrentCodeTable(codeTable) } }

        engineHandleEvent(
            .keyboard, .keyDown, key.code, key.flags.contains(.maskShift) ? 1 : key.flags.contains(.maskAlphaShift) ? 2 : 0,
            key.hasOtherModifier ? 1 : 0)
        let edit = engineHookResultSnapshot()

        switch HookCodeState(rawValue: edit.code) {
        case .willProcess, .restore, .restoreAndStartNewSession:
            let isReplaced = PHTVCharacterOutputService.replaceWord(
                with: edit, keyCode: key.code, endingWith: key.pressed, in: target(),
                settings: key.settings, skipAccessibility: key.skipsAccessibility)
            return isReplaced ? nil : key.pass
        case .replaceMacro:
            guard let match = engineMatchedMacro() else { return key.pass }
            PHTVCharacterOutputService.expandShortcut(
                match, deleting: edit.backspaceCount, endingWith: key.pressed, in: target(),
                settings: key.settings, skipAccessibility: key.skipsAccessibility)
            return nil
        default:
            guard let app = known?.app else { return key.pass }
            PHTVKeyEventSenderService.follow(edit.extCode, codeTable: usesUnicode ? 0 : codeTable, app: app)
            return app.isCliTarget && typeInTerminal(key) ? nil : key.pass
        }
    }

    /// Letters that macOS is going to replace have to reach the app as they are
    /// typed. Whether it does so there only matters for a word that could still
    /// become one of its shortcuts.
    private static func mayBeTextReplacement(_ key: Key) -> Bool {
        key.settings.usesMacros && !key.skipsAccessibility && engineMayBeTextReplacement(key.code, isShifted: key.isShifted)
            && PHTVSystemTextReplacementService.canUseNativeTextReplacementMode(
                enabled: PHTVSystemTextReplacementService.isEnabled(), inputType: key.settings.inputType)
    }

    /// In a terminal PHTV posts its events further down the line. A key that
    /// simply passed could overtake them, so PHTV types it as well.
    private static func typeInTerminal(_ key: Key) -> Bool {
        guard !key.hasOtherModifier, EngineMacroKeyMap.character(for: UInt32(key.code)) != 0,
              let character = PHTVPressedKey.ownCharacter(of: key.event) else { return false }
        PHTVKeyEventSenderService.sendText([character])
        return true
    }

    // MARK: - Shift, Control, Option, Command, Fn

    private static func modifierChanged(_ key: Key) -> Answer {
        let settings = key.settings, flags = key.flags.rawValue
        let lastFlags = PHTVModifierRuntimeStateService.lastFlagsValue()
        guard let flagsBefore = PHTVHotkeyService.flagsBeforeRelease(ofKeyCode: key.code, flags: flags) else {
            // A key that is reported down a second time is not a new press.
            guard flags != lastFlags else { return key.pass }
            let press = PHTVEventContextBridgeService.handleModifierPress(
                withFlags: flags,
                keyCode: key.code,
                restoreOnEscape: settings.restoreOnEscape,
                customEscapeKey: settings.customEscapeKey,
                pauseKeyEnabled: settings.pauseKeyEnabled,
                pauseKeyCode: settings.pauseKey,
                currentLanguage: settings.language,
                switchHotkey: settings.switchKeyStatus,
                switchHotkey2: settings.switchKey2Status)
            if press.shouldUpdateLanguage { PHTVEngineRuntimeFacade.setCurrentLanguage(press.language) }
            return key.pass
        }

        let convertHotkey = PHTVConvertToolHotkeyService.currentHotkey()
        let release = PHTVEventContextBridgeService.handleModifierRelease(
            oldFlags: flagsBefore,
            newFlags: flags,
            shortcutFlags: lastFlags,
            keyCode: key.code,
            restoreOnEscape: settings.restoreOnEscape,
            customEscapeKey: settings.customEscapeKey,
            switchHotkey: settings.switchKeyStatus,
            switchHotkey2: settings.switchKey2Status,
            convertHotkey: convertHotkey,
            emojiEnabled: settings.enableEmojiHotkey,
            emojiModifiers: settings.emojiHotkeyModifiers,
            emojiKeyCode: settings.emojiHotkeyKeyCode,
            tempOffSpellingEnabled: settings.tempOffSpelling,
            tempOffEngineEnabled: settings.tempOffEngine,
            pauseKeyEnabled: settings.pauseKeyEnabled,
            pauseKeyCode: settings.pauseKey,
            currentLanguage: settings.language)

        // The key that gives the typed letters back was pressed on its own.
        if release.shouldAttemptRestore, engineRestoreToRawKeys() {
            _ = PHTVCharacterOutputService.replaceWord(
                with: engineHookResultSnapshot(), keyCode: KeyCode.noKey, endingWith: nil, in: prepareTarget(of: key),
                settings: settings, skipAccessibility: key.skipsAccessibility)
            // The app saw the key go down, so it must see it go up.
            return key.pass
        }
        if release.shouldUpdateLanguage { PHTVEngineRuntimeFacade.setCurrentLanguage(release.language) }

        if PHTVRuntimeUIBridgeService.handleModifierReleaseHotkeyActionFromRuntime(release.releaseAction) {
            PHTVModifierRuntimeStateService.setHasJustUsedHotKeyValue(true)
            let passes = PHTVHotkeyService.shouldPassThroughModifierReleaseEvent(
                forReleaseAction: release.releaseAction,
                switchHotkey: settings.switchKeyStatus,
                switchHotkey2: settings.switchKey2Status,
                convertHotkey: convertHotkey,
                emojiEnabled: settings.enableEmojiHotkey,
                emojiHotkeyKeyCode: settings.emojiHotkeyKeyCode)
            return passes ? key.pass : nil
        }
        switch PHTVModifierReleaseAction(rawValue: release.releaseAction) {
        case .tempOffSpelling: engineTempOffSpellChecking()
        case .tempOffEngine: engineTempOff()
        default: break
        }
        PHTVModifierRuntimeStateService.setHasJustUsedHotKeyValue(false)
        return key.pass
    }
}
