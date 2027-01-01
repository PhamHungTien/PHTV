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
        let result: Answer = autoreleasepool { answer(to: event, type: type, proxy: proxy) }
        PHTVCallbackLatencyMonitor.record(startedAt: start, type: type)
        return result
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

        switch type {
        case .keyDown:
            defer { PHTVFocusedPlace.keyPassed(key.code, flags: key.flags) }
            return keyDown(&key)
        case .keyUp:
            if key.typesInPause { event.flags = key.flagsWithoutPauseKey }
            return pass
        case .flagsChanged:
            defer { PHTVFocusedPlace.modifiersChanged(key.flags) }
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
        /// What is typed with the pause key held down stays as it is.
        var isVietnamese: Bool { settings.language != 0 && !isPaused }
        /// Some apps answer Accessibility late, or not while they are busy.
        var skipsAccessibility: Bool { app.prefersLowLatencyEventContext }
        var hasOtherModifier: Bool { flags.hasOtherModifier }
        /// It writes or deletes a letter, and the cursor stays in its field.
        var isTyping: Bool { !PHTVFocusedPlace.movesFocus(code, flags: flags) }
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

        private var pauseKey: PHTVModifier? {
            settings.pauseKeyEnabled == 0 ? nil : PHTVModifier(keyCode: UInt16(truncatingIfNeeded: settings.pauseKey))
        }
        /// Every event says itself which modifiers are down, so nothing is left
        /// behind when nobody sees the pause key go up.
        var isPaused: Bool { pauseKey.map(flags.contains) ?? false }
        /// The key writes a letter or a sign, which the pause key must not
        /// change. An arrow, or a key with Command, is a shortcut and keeps it.
        var typesInPause: Bool {
            guard let pauseKey, flags.contains(pauseKey), EngineMacroKeyMap.character(for: UInt32(code)) != 0 else { return false }
            return PHTVModifier.allCases.allSatisfy { $0 == pauseKey || $0 == .shift || !flags.contains($0) }
        }
        var flagsWithoutPauseKey: CGEventFlags {
            CGEventFlags(rawValue: flags.rawValue & ~(pauseKey?.flag ?? 0))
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

    /// Finds out where the key goes and has everything sent there. That can
    /// take a moment, so only for a key that changes the text before it.
    private static func prepareTarget(of key: Key) -> PHTVKeyTarget {
        let target = PHTVAppContextService.keyTarget(eventBundleId: key.bundleId, skipAccessibility: key.skipsAccessibility)
        PHTVKeyEventSenderService.use(target, for: key.event, proxy: key.proxy)
        return target
    }

    // MARK: - A key goes down

    private static let lastKeyWasVietnamese = OSAllocatedUnfairLock(initialState: true)

    private static func keyDown(_ key: inout Key) -> Answer {
        // Fn makes a key of its own when it is pressed.
        if key.code == KeyCode.globe { return key.pass }
        let settings = key.settings
        if key.typesInPause { key.event.flags = key.flagsWithoutPauseKey }
        if settings.performLayoutCompat != 0 { key.code = PHTVKeyboardLayout.usKeyCode(for: key.event, fallback: key.code) }

        interruptModifiers()
        if let action = shortcut(in: settings, where: { $0.isPressed(key: key.code, flags: key.flags) }) {
            // One press is one action, however long the key stays down.
            if key.event.getIntegerValueField(.keyboardEventAutorepeat) == 0 { PHTVRuntimeUIBridgeService.perform(action) }
            return nil
        }

        let isElsewhere = keysGoElsewhere(key.pid)
        let isInjectedText = PHTVInjectedTextService.isInjectedText(key.event)
        let focus = PHTVTextFocusSessionService.transition(
            bundleId: key.bundleId, pid: key.pid, skipAccessibility: key.skipsAccessibility)
        if focus.reset || isElsewhere || isInjectedText {
            PHTVEnglishCapitals.reset()
            PHTVEngineSessionService.requestNewSessionInternal(allowUppercasePrime: false)
        }
        guard !focus.bypass, !isInjectedText else { return key.pass }
        let beginsSentence = settings.upperCaseFirstChar != 0 && !key.isUppercaseExcluded && beginsSentence(with: key)
        let isVietnamese = key.isVietnamese
        let wasVietnamese = lastKeyWasVietnamese.withLock { last in
            defer { last = isVietnamese }
            return last
        }
        // Neither language knows what was typed in the other.
        if isVietnamese != wasVietnamese {
            if isVietnamese { engineForgetWord() } else { engineResetInputSession() }
            PHTVKeyEventSenderService.forgetLetterLengths()
        }
        // By the time the word needs a correction, the answer is there.
        if isVietnamese || settings.expandsMacrosInEnglish, key.isTyping, !key.skipsAccessibility {
            PHTVFocusedPlace.prepare(in: key.bundleId)
        }
        guard isVietnamese else { return typeEnglish(&key, beginsSentence: beginsSentence) }
        if beginsSentence { enginePrimeUpperCaseFirstChar() }

        // Another keyboard than ABC is on, and Vietnamese is not wanted there.
        if settings.otherLanguage != 0, !PHTVInputSourceLanguageService.shouldAllowVietnameseForOtherLanguageMode() { return key.pass }
        // Two Vietnamese input methods must not compose the same keys.
        if PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod() { return key.pass }
        return typeVietnamese(key)
    }

    /// The cursor may be where a sentence begins, and nobody has looked yet.
    private static let mayBeginSentence = OSAllocatedUnfairLock(initialState: true)

    static func setMayBeginSentence(_ mayBegin: Bool) { mayBeginSentence.withLock { $0 = mayBegin } }

    /// Whether the text before the cursor says that a sentence begins. Asked
    /// with the first letter after the cursor has moved.
    private static func beginsSentence(with key: Key) -> Bool {
        let movesCursor = key.hasOtherModifier || key.code == KEY_TAB || EngineInputClassification.isNavigationKey(key.code)
        let isText = !key.hasOtherModifier && key.code != KEY_SPACE && EngineMacroKeyMap.character(for: UInt32(key.code)) != 0
        let asks = mayBeginSentence.withLock { mayBegin in
            if movesCursor { mayBegin = true }
            guard mayBegin, isText else { return false }
            mayBegin = false
            return true
        }
        return asks && !key.skipsAccessibility && PHTVFocusedText.beginsSentence()
    }

    // MARK: - English

    /// Only capitals and shortcuts. Everything else is the business of the app.
    private static func typeEnglish(_ key: inout Key, beginsSentence: Bool) -> Answer {
        let settings = key.settings
        PHTVEnglishCapitals.follow(
            key.event, keyCode: key.code, flags: &key.flags, settings: settings, isExcluded: key.isUppercaseExcluded,
            beginsSentence: beginsSentence)
        guard settings.expandsMacrosInEnglish else { return key.pass }

        // Left over from Vietnamese in another app it would hide a shortcut.
        PHTVEngineRuntimeFacade.setNativeSystemTextReplacementMode(false)
        engineHandleEnglishMode(.keyDown, key.code, key.isShifted, key.hasOtherModifier)
        guard engineHookCode() == EngineSignalCode.replaceMacro, let match = engineMatchedMacro() else { return key.pass }
        PHTVCharacterOutputService.expandShortcut(
            match, deleting: engineHookBackspaceCount(), endingWith: key.pressed, in: prepareTarget(of: key), settings: settings)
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

        // Here every letter depends on the place, elsewhere only one that
        // corrects something. The first letter does not wait for the answer.
        let codeTable = key.settings.codeTable
        let dependsOnPlace = key.app.isTerminalApp || key.app.isIDEApp || EngineInputClassification.isDoubleCodeTable(codeTable)
        if dependsOnPlace, key.isTyping, key.skipsAccessibility || PHTVFocusedPlace.isKnown(in: key.bundleId),
           target().app.isCliTarget {
            PHTVCliRuntimeStateService.updateSpeedFactor(forNowMachTime: mach_absolute_time())
        }
        PHTVEngineRuntimeFacade.setNativeSystemTextReplacementMode(
            mayBeTextReplacement(key) && target().appliesTextReplacements)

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
                with: edit, keyCode: key.code, endingWith: key.pressed, in: target(), settings: key.settings)
            return isReplaced ? nil : key.pass
        case .replaceMacro:
            guard let match = engineMatchedMacro() else { return key.pass }
            PHTVCharacterOutputService.expandShortcut(
                match, deleting: edit.backspaceCount, endingWith: key.pressed, in: target(), settings: key.settings)
            return nil
        default:
            PHTVKeyEventSenderService.follow(edit.extCode, codeTable: usesUnicode ? 0 : codeTable, app: target().app)
            return known?.app.isCliTarget == true && typeInTerminal(key) ? nil : key.pass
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

    private static let modifiers = OSAllocatedUnfairLock(initialState: PHTVModifierPresses())

    /// Another key or a click: the modifiers that are down belong to it.
    static func interruptModifiers() { modifiers.withLock { $0.interrupt() } }

    /// Switching the language, converting the clipboard, the emoji picker.
    private static func shortcut(in settings: PHTVRuntimeSettings, where isPressed: (PHTVHotkey) -> Bool) -> PHTVHotkeyAction? {
        let hotkeys: [(PHTVHotkey?, PHTVHotkeyAction)] = [
            (PHTVHotkey(status: settings.switchKeyStatus), .switchLanguage),
            (PHTVHotkey(status: settings.switchKey2Status), .switchLanguage),
            (PHTVHotkey(status: PHTVConvertToolHotkeyService.currentHotkey()), .convertClipboard),
            (settings.enableEmojiHotkey == 0 ? nil
                : PHTVHotkey(pickerKeyCode: settings.emojiHotkeyKeyCode, modifiers: settings.emojiHotkeyModifiers), .openPicker),
        ]
        return hotkeys.first { hotkey, _ in hotkey.map { isPressed($0) } ?? false }?.1
    }

    /// The app always gets the event: it saw the key go down, so it must see it
    /// go up.
    private static func modifierChanged(_ key: Key) -> Answer {
        let (code, flags, target) = (key.code, key.flags, key.pid)
        let released = modifiers.withLock { $0.change(key: code, flags: flags, in: target) }
        guard released != 0 else { return key.pass }

        let settings = key.settings
        // The key that gives the typed letters back, pressed on its own.
        if settings.restoreOnEscape != 0, let restoreKey = PHTVModifier(keyCode: UInt16(truncatingIfNeeded: settings.customEscapeKey)),
           released & PHTVModifier.allFlags == restoreKey.flag, engineRestoreToRawKeys() {
            _ = PHTVCharacterOutputService.replaceWord(
                with: engineHookResultSnapshot(), keyCode: KeyCode.noKey, endingWith: nil, in: prepareTarget(of: key),
                settings: settings)
        } else if let action = shortcut(in: settings, where: { $0.isPressed(released: released) }) {
            PHTVRuntimeUIBridgeService.perform(action)
        } else if settings.tempOffSpelling != 0, released & PHTVModifier.control.flag != 0 {
            engineTempOffSpellChecking()
        } else if settings.tempOffEngine != 0, released & PHTVModifier.command.flag != 0 {
            engineTempOff()
        }
        return key.pass
    }
}
