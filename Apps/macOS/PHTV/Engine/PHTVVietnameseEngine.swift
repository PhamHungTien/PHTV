//
//  PHTVVietnameseEngine.swift
//  PHTV
//
//  Turns the keys of Telex, VNI and Simple Telex into Vietnamese.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

/// Follows what is typed, one key at a time, and says what has to change on
/// screen. `docs/ENGINE.md` describes how; the short names of the state are
/// those of OpenKey.
///
/// The engine never sees the text of the app. It only knows the word at the
/// cursor and the words before it, as far back as it could follow them.
final class PHTVVietnameseEngine {
    // MARK: - What the last key changed

    /// What the app has to do, a `HookCodeState`.
    var hCode = HookCodeState.doNothing.rawValue
    /// What kind of key it was, a `HookKeyKind`.
    var hExt = HookKeyKind.none.rawValue
    /// So many letters go away before the cursor…
    var hBPC = 0
    /// …and so many of `hData` take their place, the last letter first.
    var hNCC = 0
    var hData = [UInt32](repeating: 0, count: ENGINE_MAX_BUFF)
    /// The shortcut that was found, for `replaceMacro`.
    var hMacroData: [UInt32] = []
    var matchedMacro: PHTVMacroLookup.Match?

    // MARK: - The word at the cursor

    /// Its letters: a key code with the flags for capital, hat, hook and tone.
    var typingWord = [UInt32](repeating: 0, count: ENGINE_MAX_BUFF)
    /// How many letters there are.
    var idx = 0
    /// The beginning of a word that is longer than `typingWord`.
    var longWordHelper: [UInt32] = []

    /// The keys that were pressed for it, and how many.
    var keyStates = [UInt32](repeating: 0, count: ENGINE_MAX_BUFF)
    var stateIdx = 0
    /// False once the word took more keys than the buffer holds.
    var keyStatesAreComplete = true

    /// The spelling is wrong, so keys for marks are letters.
    var tempDisableKey = false
    var spellingOK = false
    var spellingVowelOK = false

    /// Where the vowels of the word begin (VSI) and end (VEI), and which of
    /// them takes the tone (VWSM).
    var vowelCount = 0
    var VSI = 0
    var VEI = 0
    var VWSM = 0

    var isCorect = false
    var isChanged = false
    /// The key writes a capital, or the upper of its two signs.
    var isCaps = false
    var isCapsLockOn = false
    var skipGrammarMarkNormalizationOnce = false
    var hasQuickTelexExpansionInSession = false
    /// A tone key was shown as a letter because it ends an English word.
    var tookToneKeyAsLetter = false
    /// macOS is about to put its own text in place of the current word.
    var macOSReplacesWord = false

    // MARK: - What was typed before it

    /// Finished words, spaces and signs, the last of them last. Backspace
    /// opens them again.
    var typingStates: [[UInt32]] = []
    /// The spaces after the last word.
    var spaceCount = 0
    /// The signs after it.
    var specialChar: [UInt32] = []
    /// All since the last space, as it is on screen and as the keys were
    /// pressed: what a shortcut is compared with.
    var hMacroKey: [UInt32] = []
    var hMacroRawKey: [UInt32] = []

    /// Whether the next letter begins a sentence.
    struct Capitals {
        var isNext = false
        /// "phtv.vn" has no sentence after the dot, "Xong. " has one.
        var needsSpace = false
        var isInEllipsis = false
    }
    var capitals = Capitals()
    /// The first letter of this word became a capital on its own.
    var shouldUpperCaseEnglishRestore = false

    // MARK: - A word shown as typed

    /// The word is on screen as typed, because it cannot be Vietnamese.
    var autoEnglishSessionActive = false
    /// What Telex makes of the same keys meanwhile: the word may turn out to
    /// be Vietnamese after all.
    var composedReading: PHTVVietnameseEngine?
    /// The word before the key that showed it is foreign.
    var wordBeforeForeignKey: TypedWord?
    /// With that key, a common English word began like it.
    var beganInEnglish = false
    /// Off in an engine that only composes the other reading of a word.
    var showsForeignWordsAsTyped = true
    /// Off in the engine that tries the other reading of such a word.
    var takesToneKeysAsLetters = true

    // MARK: - Settings

    /// The settings of the app, read once a key.
    var settings = PHTVRuntimeSettings() {
        didSet {
            method = .of(settings.inputType)
            detector.extraOnsets = .init(custom: settings.customConsonantRows, isQuick: settings.quickStartConsonant != 0)
        }
    }
    private(set) var method = PHTVTypingMethod.telex
    var detector = PHTVWordDetector()
    /// The user switched the spelling check off for this word.
    var isSpellCheckingPaused = false
    /// The user switched the engine off until the next word.
    var willTempOffEngine = false

    var isSpellCheckingEnabled: Bool { settings.checkSpelling != 0 && !isSpellCheckingPaused }

    func readSettings() {
        // An engine that only composes gets them from the one that asks.
        guard showsForeignWordsAsTyped else { return }
        settings = PHTVEngineRuntimeFacade.settings
        detector.dictionaries = PHTVDictionaries.current
    }

    func vKeyInit() {
        readSettings()
        resetInputSession()
        vPrimeUpperCaseFirstChar()
    }

    /// The cursor is where a sentence begins.
    func vPrimeUpperCaseFirstChar() {
        readSettings()
        guard settings.capitalizesVietnamese else { return }
        capitals.isNext = true
        capitals.isInEllipsis = false
    }

    func vTempOffSpellChecking() {
        readSettings()
        if settings.checkSpelling != 0 { isSpellCheckingPaused.toggle() }
    }

    func vTempOffEngine(_ off: Bool) { willTempOffEngine = off }

    // MARK: - Sessions

    /// The word is finished: nothing typed next may change it. Only Backspace
    /// opens it again, from the history.
    func closeWord() {
        idx = 0
        stateIdx = 0
        keyStatesAreComplete = true
        tempDisableKey = false
        longWordHelper.removeAll()
        skipGrammarMarkNormalizationOnce = false
        shouldUpperCaseEnglishRestore = false
        stopShowingWordAsTyped()
        hasQuickTelexExpansionInSession = false
        tookToneKeyAsLetter = false
        if macOSReplacesWord {
            typingStates.removeAll()
            macOSReplacesWord = false
        }
    }

    func startNewSession() {
        closeWord()
        hBPC = 0
        hNCC = 0
        spaceCount = 0
        capitals = Capitals()
    }

    /// The cursor is somewhere else now. Nothing of what came before may be
    /// sent there.
    func resetInputSession() {
        startNewSession()
        hCode = HookCodeState.doNothing.rawValue
        hExt = HookKeyKind.wordBreak.rawValue
        hMacroKey.removeAll()
        hMacroRawKey.removeAll()
        hMacroData.removeAll()
        matchedMacro = nil
        specialChar.removeAll()
        typingStates.removeAll()
        willTempOffEngine = false
        isSpellCheckingPaused = false
    }

    // MARK: - Every key

    func vKeyHandleEvent(event: VKeyEvent, state: VKeyEventState, data: UInt16, capsStatus: UInt8, otherControlKey: Bool) {
        readSettings()
        if data == KEY_ESC, settings.restoreOnEscape != 0, idx > 0, restoreToRawKeys() { return }

        // Caps Lock leaves signs and digits as they are.
        isCapsLockOn = capsStatus == 2
        isCaps = capsStatus == 1 || isCapsLockOn && isLetterKey(data)
        let isShiftedNumber = isNumberKey(data) && capsStatus == 1
        // "[" and "]" type "ơ" and "ư" at the beginning of a word ("ph]" is
        // "phư") and end a longer one ("terminal[").
        let endsWord = event == .mouse || isBreakKey(data) || isShiftedNumber
            || isBracketKey(data) && (getEnglishLookupStateLength() > 2 || autoEnglishSessionActive)

        if endsWord || otherControlKey || idx == 0 && isNumberKey(data) {
            handleWordBreak(state: state, data: data, capsStatus: capsStatus, endsWord: endsWord, otherControlKey: otherControlKey)
        } else if data == KEY_SPACE {
            handleSpace()
        } else if data == KEY_DELETE {
            handleDelete()
        } else {
            handleMainFlow(data)
        }
    }

    // MARK: - Signs, Return, arrows, shortcuts of the app, clicks

    private func handleWordBreak(state: VKeyEventState, data: UInt16, capsStatus: UInt8, endsWord: Bool, otherControlKey: Bool) {
        hCode = HookCodeState.doNothing.rawValue
        hBPC = 0; hNCC = 0; hExt = HookKeyKind.wordBreak.rawValue

        if !(isMacroBreakCode(data) && expandShortcut()), endsWord {
            finishWord(HookCodeState.restoreAndStartNewSession.rawValue, endingWith: data)
        }

        // With Option a key writes another sign, or an accent for the next one.
        let writesSign = state == .keyDown && !otherControlKey && isSignKey(data)
        let sign = UInt32(data) | (capsStatus == 1 ? CAPS_MASK : 0)
        if writesSign {
            if spaceCount > 0 { saveWord(UInt32(KEY_SPACE), spaceCount); spaceCount = 0 } else { saveWord() }
            specialChar.append(sign)
            hExt = HookKeyKind.letter.rawValue
        } else {
            specialChar.removeAll()
            typingStates.removeAll()
        }

        let capitalsBefore = capitals
        if hCode == HookCodeState.doNothing.rawValue { startNewSession() } else { closeWord() }
        isSpellCheckingPaused = false
        willTempOffEngine = false

        if settings.usesMacros {
            if !writesSign {
                hMacroKey.removeAll()
                hMacroRawKey.removeAll()
            } else if hCode == HookCodeState.doNothing.rawValue {
                hMacroKey.append(sign)
                hMacroRawKey.append(sign)
            } else {
                rebuildMacroKeys()
            }
        }
        if settings.capitalizesVietnamese { capitals = nextCapitals(after: data, capsStatus, before: capitalsBefore) }
    }

    // MARK: - Space

    private func handleSpace() {
        // macOS turns the second of two spaces into ". ".
        let isSecondSpace = spaceCount > 0
        hBPC = 0; hNCC = 0; hExt = HookKeyKind.letter.rawValue

        if !expandShortcut() { finishWord(HookCodeState.restore.rawValue, endingWith: KEY_SPACE) }
        spaceCount += 1

        if settings.usesMacros {
            hMacroKey.removeAll()
            hMacroRawKey.removeAll()
        }
        if settings.capitalizesVietnamese {
            if isSecondSpace, settings.doubleSpacePeriod != 0 {
                capitals = Capitals(isNext: true)
            } else {
                capitals.needsSpace = false
            }
        }
        if spaceCount == 1 {
            if specialChar.isEmpty { saveWord() } else { saveSpecialChar() }
        }
        closeWord()
        isSpellCheckingPaused = false
        willTempOffEngine = false
    }

    // MARK: - Backspace

    private func handleDelete() {
        defer { rebuildMacroKeys() }
        hCode = HookCodeState.doNothing.rawValue
        hBPC = 0; hNCC = 0; hExt = HookKeyKind.delete.rawValue
        if takeBackLastKey() { return }
        tempDisableKey = false
        stopShowingWordAsTyped()
        hasQuickTelexExpansionInSession = false

        if !specialChar.isEmpty {
            specialChar.removeLast()
            if specialChar.isEmpty { restoreLastTypingState() }
            return
        }
        if spaceCount > 0 {
            spaceCount -= 1
            if spaceCount == 0 { restoreLastTypingState() }
            return
        }
        let shown = shownWord()
        if idx > 0 {
            removeLastLetter()
            rebuildKeyStates()
            if isSpellCheckingEnabled { checkSpelling() }
        }
        if idx == 0 {
            let capitalsBefore = capitals
            startNewSession()
            capitals = capitalsBefore
            restoreLastTypingState()
        } else {
            checkGrammar(deltaBackSpace: 1)
            alignOutput(withShown: shown, key: KEY_DELETE)
        }
    }

    // MARK: - Letters, digits and marks

    private func handleMainFlow(_ data: UInt16) {
        if willTempOffEngine {
            // These letters are not followed, so what came before them no
            // longer says what is next to the cursor.
            startNewSession()
            specialChar.removeAll(); typingStates.removeAll()
            hMacroKey.removeAll(); hMacroRawKey.removeAll()
            hCode = HookCodeState.doNothing.rawValue; hExt = HookKeyKind.letter.rawValue
            return
        }

        if spaceCount > 0 {
            let spaces = spaceCount, capitalsBefore = capitals
            startNewSession()
            capitals = capitalsBefore
            saveWord(UInt32(KEY_SPACE), spaces)
        } else if !specialChar.isEmpty {
            saveSpecialChar()
        }

        let key = UInt32(data) | (isCaps ? CAPS_MASK : 0)
        let shown = shownWord(), wordBeforeKey = typedWord
        hCode = HookCodeState.doNothing.rawValue
        hBPC = 0; hNCC = 0; hExt = HookKeyKind.letter.rawValue
        insertState(data, isCaps)
        if let composedReading {
            composedReading.settings = settings
            composedReading.detector = detector
            composedReading.type(key)
        }
        // Runs after the session bookkeeping above: a key typed right after a
        // space belongs to a new word, not to the one before it (issue #244).
        if keepsNativeTextReplacementPrefixRaw(data) { return }

        let isLetter = !isSpecialKey(data) || !acceptsMark(data)
        if autoEnglishSessionActive {
            insertKey(data, isCaps)
        } else {
            let endsEnglishWord = shouldBypassSpecialKeyForEnglishWordConflict(data)
            if !endsEnglishWord, composeVietnameseAfterAll(data) {
                // `alignOutput` below sends what changes on screen.
                isChanged = true
            } else if endsEnglishWord || isLetter
                        || tookToneKeyAsLetter && !isMarkKey(data) && detector.beginsEnglish(keyStates.prefix(stateIdx)) {
                if settings.quickTelex != 0 && isQuickTelexKey(data) {
                    handleQuickTelex(data, isCaps)
                    rebuildMacroKeys()
                    return
                }
                insertKey(data, isCaps)
                if endsEnglishWord && isMarkKey(data) { tookToneKeyAsLetter = true }
            } else {
                handleMainKey(data, isCaps)
            }
            if settings.freeMark == 0 && !isKeyD(data) {
                checkGrammar(deltaBackSpace: hCode == HookCodeState.doNothing.rawValue ? -1 : 0)
            }
        }

        // A mark that was typed twice is taken back and typed as a letter.
        if hCode == HookCodeState.restore.rawValue { insertKey(data, isCaps) }

        if settings.capitalizesVietnamese {
            if idx == 1 && capitals.isNext && !capitals.needsSpace {
                upperCaseFirstCharacter()
                shouldUpperCaseEnglishRestore = true
            }
            capitals = Capitals()
        }

        chooseReading(wordBeforeKey: wordBeforeKey)
        alignOutput(withShown: shown, key: data)
        rebuildMacroKeys()

        // A bracket that stayed a bracket is a sign, not a letter.
        if isBracketKey(data) && isBracketKey(chr(idx - 1)) {
            if idx - (hCode == HookCodeState.willProcess.rawValue ? hBPC : 0) > 0 {
                idx -= 1
                saveWord()
            }
            idx = 0; tempDisableKey = false; stateIdx = 0; hExt = HookKeyKind.letter.rawValue
            specialChar.append(key)
        }
    }

    /// Whether a key for a tone, a hat or a hook shapes the word. A word that
    /// is spelled wrong so far still takes one when more letters could make it
    /// right.
    private func acceptsMark(_ data: UInt16) -> Bool {
        let isTone = isMarkKey(data)
        let reshapesVowel = tempDisableKey && (isKeyDouble(data) || isKeyW(data) || isBracketKey(data))
            && typingWord[..<idx].contains { $0 & (MARK_MASK | TONE_MASK | TONEW_MASK) != 0 }
        guard isTone || reshapesVowel || isKeyD(data) && takesLateD else { return !tempDisableKey }
        guard isSpellCheckingEnabled else { return true }
        checkSpelling(forceCheckVowel: true)
        guard tempDisableKey, isTone else { return true }
        return typingWord[..<idx].contains { $0 & TONEW_MASK != 0 }
            || spellingOK && !spellingVowelOK && canFixVowelWithDiacriticsForMark()
            || canFixVowelWithDiacriticsForElongatedMark(data)
            || hasMarkedElongatedTrailingVowelForMark(data)
            || hasVietnameseTransformsInTypingWord(idx) && canFixVowelWithDiacriticsForMark()
    }

    // MARK: - What the app has to change

    /// The current word as the codes the app receives.
    func shownWord() -> [UInt32] {
        (longWordHelper + typingWord.prefix(idx)).map { value in
            let code = get(value)
            // Flags left on a plain letter would make the app drop it.
            if (code & PURE_CHARACTER_MASK) != 0 { return code }
            return (code & CHAR_CODE_MASK) != 0 ? code & (CHAR_CODE_MASK | CHAR_MASK) : code & (CAPS_MASK | CHAR_MASK)
        }
    }

    /// The app must show exactly what the buffer holds. Every branch reports
    /// its own edit, and one wrong count deletes text typed before this word
    /// or leaves letters behind. So follow the reported edit on the word that
    /// was shown; when it does not lead to the buffer, send the difference.
    func alignOutput(withShown shown: [UInt32], key: UInt16) {
        let wanted = shownWord()
        var result = shown
        switch hCode {
        case HookCodeState.doNothing.rawValue:
            if key == KEY_DELETE { result.removeLast(min(1, result.count)) } else { result.append(UInt32(key) | (isCaps ? CAPS_MASK : 0)) }
        case HookCodeState.willProcess.rawValue, HookCodeState.restore.rawValue:
            guard hBPC <= result.count, hNCC <= hData.count else { result = []; break }
            result.removeLast(hBPC)
            result += hData.prefix(hNCC).reversed()
            if hCode == HookCodeState.restore.rawValue { result.append(UInt32(key) | (isCaps ? CAPS_MASK : 0)) }
        default:
            return
        }
        guard result != wanted else { return }

        let kept = zip(shown, wanted).prefix { $0 == $1 }.count
        let deleted = shown.count - kept
        let added = wanted[kept...]
        guard deleted <= ENGINE_MAX_BUFF, added.count <= hData.count else {
            // Too long to replace: let the key through and forget the word.
            startNewSession()
            hCode = HookCodeState.doNothing.rawValue
            return
        }
        hCode = HookCodeState.willProcess.rawValue
        hBPC = deleted
        hNCC = added.count
        for (i, code) in added.reversed().enumerated() { hData[i] = code }
    }
}
