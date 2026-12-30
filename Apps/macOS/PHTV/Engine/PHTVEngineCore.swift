// PHTVEngineCore.swift
// PHTV
//
// Core Vietnamese input processing engine.
//
// Made from OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
// (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
// © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.

import Foundation

// MARK: - Processing Char Table

private let processingChar: [[UInt16]] = [
    // Telex (0): s f r x j a o e w d z
    [KEY_S, KEY_F, KEY_R, KEY_X, KEY_J, KEY_A, KEY_O, KEY_E, KEY_W, KEY_D, KEY_Z],
    // VNI (1): 1 2 3 4 5 6 6 7 8 9 0
    [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0],
    // Simple Telex 1 (2)
    [KEY_S, KEY_F, KEY_R, KEY_X, KEY_J, KEY_A, KEY_O, KEY_E, KEY_W, KEY_D, KEY_Z],
    // Simple Telex 2 (3)
    [KEY_S, KEY_F, KEY_R, KEY_X, KEY_J, KEY_A, KEY_O, KEY_E, KEY_W, KEY_D, KEY_Z],
]

private let kCharKeyCode: Set<UInt16> = [
    KEY_BACKQUOTE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9,
    KEY_0, KEY_MINUS, KEY_EQUALS, KEY_LEFT_BRACKET, KEY_RIGHT_BRACKET, KEY_BACK_SLASH,
    KEY_SEMICOLON, KEY_QUOTE, KEY_COMMA, KEY_DOT, KEY_SLASH,
]

private let kBreakCode: Set<UInt16> = [
    KEY_ESC, KEY_TAB, KEY_ENTER, KEY_RETURN, KEY_LEFT, KEY_RIGHT, KEY_DOWN, KEY_UP,
    KEY_COMMA, KEY_DOT, KEY_SLASH, KEY_SEMICOLON, KEY_QUOTE, KEY_BACK_SLASH,
    KEY_MINUS, KEY_EQUALS, KEY_BACKQUOTE,
]

private let kMacroBreakCode: Set<UInt16> = [
    KEY_RETURN, KEY_COMMA, KEY_DOT, KEY_SLASH, KEY_SEMICOLON, KEY_QUOTE,
    KEY_BACK_SLASH, KEY_MINUS, KEY_EQUALS,
]

private let kAbbreviations: Set<String> = [
    "mr", "mrs", "ms", "dr", "prof", "sr", "jr", "st",
    "vs", "etc", "eg", "ie",
    "tp", "q", "p", "ths", "ts", "gs", "pgs",
]

// MARK: - Engine State

final class PHTVVietnameseEngine {

    // MARK: HookState output (corresponds to vKeyHookState)
    var hCode: Int32 = 0
    var hExt: Int32 = 0
    var hBPC: Int = 0
    var hNCC: Int = 0
    var hData: [UInt32] = Array(repeating: 0, count: ENGINE_MAX_BUFF)
    var hMacroKey: [UInt32] = []
    var hMacroRawKey: [UInt32] = []
    var hMacroData: [UInt32] = []

    // MARK: Core buffers
    var typingWord: [UInt32] = Array(repeating: 0, count: ENGINE_MAX_BUFF)
    var idx: Int = 0            // _index
    var longWordHelper: [UInt32] = []
    var typingStates: [[UInt32]] = []
    var typingStatesData: [UInt32] = []

    var keyStates: [UInt32] = Array(repeating: 0, count: ENGINE_MAX_BUFF)
    var stateIdx: Int = 0       // _stateIndex
    /// False once the word took more keys than the buffer holds.
    var keyStatesAreComplete = true

    var tempDisableKey: Bool = false

    // MARK: Spelling state
    var spellingOK: Bool = false
    var spellingFlag: Bool = false
    var spellingVowelOK: Bool = false
    var spellingEndIndex: Int = 0

    // MARK: Session-scoped vars
    var capsElem: Int = 0
    var markElem: Int = 0
    var keyVal: Int = 0
    var isCorect: Bool = false
    var isChanged: Bool = false
    var vowelCount: Int = 0
    var VSI: Int = 0            // vowelStartIndex
    var VEI: Int = 0            // vowelEndIndex
    var VWSM: Int = 0           // vowelWillSetMark
    var isRestoredW: Bool = false
    var keyForAEO: UInt16 = 0
    var isCheckedGrammar: Bool = false
    var isCaps: Bool = false
    var skipGrammarMarkNormalizationOnce: Bool = false

    var spaceCount: Int = 0
    var hasHandledMacro: Bool = false
    /// macOS is about to put its own text in place of the current word.
    var macOSReplacesWord = false
    var hasHandleQuickConsonant: Bool = false
    var willTempOffEngine: Bool = false
    var useSpellCheckingBefore: Bool = false
    var shouldUpperCaseEnglishRestore: Bool = false
    /// The word is on screen as typed, because it cannot be Vietnamese.
    var autoEnglishSessionActive: Bool = false
    /// What Telex makes of the same keys meanwhile: the word may turn out to
    /// be Vietnamese after all.
    private var composedReading: PHTVVietnameseEngine?
    /// The word before the key that showed it is foreign.
    private var wordBeforeForeignKey: TypedWord?
    /// With that key, a common English word began like it.
    private var beganInEnglish = false
    /// Off in the engine that only composes the other reading.
    private var showsForeignWordsAsTyped = true
    var hasQuickTelexExpansionInSession: Bool = false
    /// A tone key was shown as a letter because it ends an English word.
    private var tookToneKeyAsLetter = false
    /// Off in the engine that tries the other reading of such a word.
    private var takesToneKeysAsLetters = true
    var upperCaseStatus: UInt8 = 0
    var upperCaseNeedsSpaceConfirm: Bool = false
    var upperCaseEllipsisContinuation: Bool = false
    var snapshotUpperCaseFirstChar: UInt8 = 0

    var isCharKeyCode: Bool = false
    var specialChar: [UInt32] = []

    // MARK: Runtime snapshots
    var runtimeConsonantRows = PHTVCustomConsonants.spellingRows(PHTVCustomConsonants.defaults)
    var runtimeInputTypeSnapshot: Int32 = 0
    var runtimeCodeTableSnapshot: Int32 = 0

    // MARK: - Inline key helpers

    @inline(__always)
    func chr(_ i: Int) -> UInt16 {
        guard i >= 0 && i < typingWord.count else { return KEY_EMPTY }
        return UInt16(typingWord[i] & CHAR_MASK)
    }

    @inline(__always)
    func get(_ data: UInt32) -> UInt32 { getCharacterCode(data) }

    @inline(__always)
    func isKeyZ(_ k: UInt16) -> Bool { processingChar[Int(runtimeInputTypeSnapshot)][10] == k }
    @inline(__always)
    func isKeyD(_ k: UInt16) -> Bool { processingChar[Int(runtimeInputTypeSnapshot)][9] == k }
    @inline(__always)
    func isKeyS(_ k: UInt16) -> Bool { processingChar[Int(runtimeInputTypeSnapshot)][0] == k }
    @inline(__always)
    func isKeyF(_ k: UInt16) -> Bool { processingChar[Int(runtimeInputTypeSnapshot)][1] == k }
    @inline(__always)
    func isKeyR(_ k: UInt16) -> Bool { processingChar[Int(runtimeInputTypeSnapshot)][2] == k }
    @inline(__always)
    func isKeyX(_ k: UInt16) -> Bool { processingChar[Int(runtimeInputTypeSnapshot)][3] == k }
    @inline(__always)
    func isKeyJ(_ k: UInt16) -> Bool { processingChar[Int(runtimeInputTypeSnapshot)][4] == k }

    @inline(__always)
    func isKeyW(_ k: UInt16) -> Bool {
        if runtimeInputTypeSnapshot != 1 {
            return processingChar[Int(runtimeInputTypeSnapshot)][8] == k
        } else {
            return processingChar[1][8] == k || processingChar[1][7] == k
        }
    }

    @inline(__always)
    func isKeyDouble(_ k: UInt16) -> Bool {
        if runtimeInputTypeSnapshot != 1 {
            let pc = processingChar[Int(runtimeInputTypeSnapshot)]
            return pc[5] == k || pc[6] == k || pc[7] == k
        } else {
            return processingChar[1][6] == k
        }
    }

    @inline(__always)
    func isMarkKey(_ k: UInt16) -> Bool {
        if runtimeInputTypeSnapshot != 1 {
            return k == KEY_S || k == KEY_F || k == KEY_R || k == KEY_J || k == KEY_X
        } else {
            return k == KEY_1 || k == KEY_2 || k == KEY_3 || k == KEY_5 || k == KEY_4
        }
    }

    @inline(__always)
    func isBracketKey(_ k: UInt16) -> Bool { k == KEY_LEFT_BRACKET || k == KEY_RIGHT_BRACKET }

    @inline(__always)
    func isSpecialKey(_ k: UInt16) -> Bool {
        switch runtimeInputTypeSnapshot {
        case 0:
            return k == KEY_W || k == KEY_E || k == KEY_R || k == KEY_O ||
                   k == KEY_LEFT_BRACKET || k == KEY_RIGHT_BRACKET || k == KEY_A ||
                   k == KEY_S || k == KEY_D || k == KEY_F || k == KEY_J ||
                   k == KEY_Z || k == KEY_X
        case 1:
            return isNumberKey(k)
        case 2, 3:
            return k == KEY_W || k == KEY_E || k == KEY_R || k == KEY_O ||
                   k == KEY_A || k == KEY_S || k == KEY_D || k == KEY_F ||
                   k == KEY_J || k == KEY_Z || k == KEY_X
        default:
            return false
        }
    }

    /// The second key of a doubled consonant: cc → ch, nn → ng…
    @inline(__always)
    func isQuickTelexKey(_ k: UInt16) -> Bool {
        idx > 0 && chr(idx - 1) == k && vnQuickTelex[UInt32(k)] != nil
    }

    // MARK: - Runtime bridge helpers

    @inline(__always)
    func isSpellCheckingEnabled() -> Bool { phtvRuntimeCheckSpellingValue() != 0 }

    @inline(__always)
    func setSpellCheckingEnabled(_ enabled: Bool) {
        phtvRuntimeSetCheckSpellingValue(enabled ? 1 : 0)
    }

    func refreshRuntimeLayoutSnapshot() {
        runtimeConsonantRows = phtvRuntimeConsonantSpellingRows()
        runtimeInputTypeSnapshot = phtvRuntimeInputTypeValue()
        runtimeCodeTableSnapshot = phtvRuntimeCodeTableValue()
    }

    func detectorIsEnglishWord(_ keyStatesPtr: [UInt32], _ count: Int) -> Bool {
        keyStatesPtr.withUnsafeBufferPointer { ptr in
            phtvDetectorIsEnglishWordFromKeyStates(ptr.baseAddress, Int32(count)) != 0
        }
    }

    func detectorIsVietnameseWord(_ keyStatesPtr: [UInt32], _ count: Int) -> Bool {
        keyStatesPtr.withUnsafeBufferPointer { ptr in
            phtvDetectorIsVietnameseWordFromKeyStates(ptr.baseAddress, Int32(count)) != 0
        }
    }

    func detectorShouldRestoreEnglish(_ keyStatesPtr: [UInt32], _ count: Int) -> Bool {
        keyStatesPtr.withUnsafeBufferPointer { ptr in
            phtvDetectorShouldRestoreEnglishWord(ptr.baseAddress, Int32(count)) != 0
        }
    }

    @inline(__always)
    func autoRestoreEnglishModeValue() -> Int32 {
        phtvRuntimeAutoRestoreEnglishWordModeValue()
    }

    func detectorKeyStatesToString(_ keyStatesPtr: [UInt32], _ count: Int) -> String {
        var buf = [CChar](repeating: 0, count: count + 1)
        let written = keyStatesPtr.withUnsafeBufferPointer { ptr in
            phtvDetectorKeyStatesToAscii(ptr.baseAddress, Int32(count), &buf, Int32(buf.count))
        }
        guard written > 0 else { return "" }
        return String(bytes: buf.prefix(Int(written)).map { UInt8(bitPattern: $0) }, encoding: .utf8) ?? ""
    }

    func findMacro(_ macroKey: inout [UInt32], _ macroContent: inout [UInt32]) -> Bool {
        let normalized = macroKey.map { getCharacterCode($0) }
        let keyCount = Int32(normalized.count)
        let required = normalized.withUnsafeBufferPointer { ptr in
            phtvFindMacroContentForNormalizedKeys(ptr.baseAddress, keyCount, phtvRuntimeAutoCapsMacroValue(), nil, 0)
        }
        if required < 0 { macroContent = []; return false }
        if required == 0 { macroContent = []; return true }

        // In a native Text Replacement context, leave system entries to
        // macOS only for an exact match. Capitalized variants are expanded by
        // PHTV because native substitution may not recognize them. If
        // PHTV consumes it here, macOS would expand it a second time.
        if phtvRuntimeNativeSystemTextReplacementEnabled() != 0,
           PHTVEngineRuntimeFacade.engineDataMatchedMacroSnippetType()
                == EngineMacroSnippetType.systemTextReplacement,
           PHTVEngineRuntimeFacade.engineDataMatchedMacroIsExactMatch() {
            macroContent = []
            macOSReplacesWord = true
            return false
        }

        macroContent = [UInt32](repeating: 0, count: Int(required))
        let actual = normalized.withUnsafeBufferPointer { ptr in
            macroContent.withUnsafeMutableBufferPointer { outPtr in
                phtvFindMacroContentForNormalizedKeys(ptr.baseAddress, keyCount, phtvRuntimeAutoCapsMacroValue(), outPtr.baseAddress, required)
            }
        }
        if actual < 0 { macroContent = []; return false }
        if actual < required { macroContent = Array(macroContent.prefix(Int(actual))) }
        return true
    }

    // MARK: - Vietnamese word helpers (EngineVietnameseHelpers.inc)

    func isVietnameseWordFromTypingWord(_ length: Int) -> Bool {
        guard length > 0 else { return false }
        let len = min(length, 30)
        var buf = [UInt32](repeating: 0, count: len)
        for i in 0..<len { buf[i] = typingWord[i] & 0x3F }
        return buf.withUnsafeBufferPointer { ptr in
            phtvDetectorIsVietnameseWordFromKeyStates(ptr.baseAddress, Int32(len)) != 0
        }
    }

    func isVietnameseFromCanonicalTelex(_ length: Int) -> Bool {
        // The dictionary has "wowcs" for "ước", but this "w" stayed a "w".
        guard length > 0, chr(0) != KEY_W else { return false }
        var buf = [UInt32](repeating: 0, count: 64)
        var len = 0
        var toneKey: UInt32 = 0
        for i in 0..<min(length, typingWord.count) where len < 60 {
            let tw = typingWord[i]
            let baseKey = tw & 0x3F
            if baseKey == UInt32(KEY_D) && (tw & TONE_MASK) != 0 {
                buf[len] = UInt32(KEY_D); len += 1
                buf[len] = UInt32(KEY_D); len += 1
            } else if (tw & STANDALONE_MASK) == 0 && (tw & TONE_MASK) != 0 && isConsonant(UInt16(baseKey)) == false {
                buf[len] = baseKey; len += 1
                buf[len] = baseKey; len += 1
            } else {
                buf[len] = baseKey; len += 1
            }
            if (tw & (TONEW_MASK | STANDALONE_MASK)) != 0 && len < 62 {
                buf[len] = UInt32(KEY_W); len += 1
            }
            if (tw & MARK1_MASK) != 0 { toneKey = UInt32(KEY_S) }
            else if (tw & MARK2_MASK) != 0 { toneKey = UInt32(KEY_F) }
            else if (tw & MARK3_MASK) != 0 { toneKey = UInt32(KEY_R) }
            else if (tw & MARK4_MASK) != 0 { toneKey = UInt32(KEY_X) }
            else if (tw & MARK5_MASK) != 0 { toneKey = UInt32(KEY_J) }
        }
        if toneKey != 0 && len < 62 { buf[len] = toneKey; len += 1 }
        guard len >= 2, !hasLetterThatReadsAsTone(length) else { return false }
        let slice = Array(buf.prefix(len))
        return slice.withUnsafeBufferPointer { ptr in
            phtvDetectorIsVietnameseWordFromKeyStates(ptr.baseAddress, Int32(len)) != 0
        }
    }

    /// "êps" is written with the keys of "ếp", but it is not that word. The
    /// "r" of "tra" and "micrô" is only a letter.
    private func hasLetterThatReadsAsTone(_ length: Int) -> Bool {
        guard runtimeInputTypeSnapshot != 1 else { return false }
        let word = Array(typingWord.prefix(length))
        return word.indices.contains { index in
            guard index > 0, let mark = markMask(for: chrOf(word[index])), !(index == 1 && chrOf(word[1]) == KEY_R) else { return false }
            var other = word
            other.remove(at: index)
            other[0] |= mark
            let (letters, tone) = spelled(other)
            return PHTVVietnameseSyllable.isPossible(letters, tone: tone)
        }
    }

    func shouldPreferEnglishForExtendedConsonantWord(_ keySlice: [UInt32], englishLength: Int) -> Bool {
        guard englishLength > 0, detectorIsEnglishWord(keySlice, englishLength) else { return false }

        let firstKey = UInt16(keySlice[0] & UInt32(CHAR_MASK))
        let quickStart = phtvRuntimeQuickStartConsonantEnabled() != 0

        switch firstKey {
        case KEY_Z:
            return true
        case KEY_F, KEY_J:
            return !quickStart
        default:
            return false
        }
    }

    func shouldRespectExtendedConsonantLayoutInNonVietnameseMode(_ keySlice: [UInt32], englishLength: Int) -> Bool {
        guard englishLength > 0 else { return false }

        let firstKey = UInt16(keySlice[0] & UInt32(CHAR_MASK))
        let customMatch = PHTVCustomConsonants.matchesPrefix(
            keySlice.prefix(englishLength).map { UInt16($0 & UInt32(CHAR_MASK)) },
            rows: phtvRuntimeCustomConsonantRows())
        let quickStart = phtvRuntimeQuickStartConsonantEnabled() != 0
        return customMatch || (quickStart && [KEY_F, KEY_J, KEY_W].contains(firstKey))
    }

    func hasVietnameseDictionaryMatchForAutoRestore(_ keySlice: [UInt32], englishLength: Int, typingLength: Int) -> Bool {
        if shouldPreferEnglishForExtendedConsonantWord(keySlice, englishLength: englishLength) {
            return false
        }
        if englishLength > 0 && detectorIsVietnameseWord(keySlice, englishLength) {
            return true
        }
        // Once Telex has already transformed the typing buffer, stripping it back to raw
        // base letters can create false Vietnamese matches like "qưen" -> "quen".
        if hasVietnameseTransformsInTypingWord(typingLength) {
            return isVietnameseFromCanonicalTelex(typingLength)
        }
        return isVietnameseWordFromTypingWord(typingLength) || isVietnameseFromCanonicalTelex(typingLength)
    }

    /// The raw keys can only stand in for the word when they cover all of it.
    var canRestoreRawKeys: Bool {
        idx > 0 && idx <= stateIdx && keyStatesAreComplete && longWordHelper.isEmpty
    }

    func checkRestoreIfWrongSpelling(_ handleCode: Int32) -> Bool {
        // Never delete more composed characters than the retained raw keys can
        // reconstruct, including after focus changes or interrupted sessions.
        guard canRestoreRawKeys, idx <= typingWord.count,
              stateIdx <= ENGINE_MAX_BUFF, stateIdx <= keyStates.count,
              stateIdx <= hData.count else { return false }
        for ii in 0..<min(idx, typingWord.count) {
            if !isConsonant(chr(ii)) &&
               ((typingWord[ii] & MARK_MASK) != 0 || (typingWord[ii] & TONE_MASK) != 0 || (typingWord[ii] & TONEW_MASK) != 0) {
                hCode = handleCode
                hBPC = idx
                let copyCount = min(stateIdx, min(typingWord.count, min(keyStates.count, hData.count)))
                hNCC = copyCount
                for i in 0..<copyCount {
                    typingWord[i] = keyStates[i]
                    hData[copyCount - 1 - i] = typingWord[i]
                }
                idx = copyCount
                return true
            }
        }
        return false
    }

    // MARK: - Session operations (EngineSessionInsert.inc + EngineSessionPersist.inc)

    func setKeyData(_ index: Int, _ keyCode: UInt16, _ isCaps: Bool) {
        guard index >= 0 && index < ENGINE_MAX_BUFF else { return }
        typingWord[index] = UInt32(keyCode) | (isCaps ? CAPS_MASK : 0)
    }

    func insertKey(_ keyCode: UInt16, _ isCaps: Bool, _ isCheckSpelling: Bool = true) {
        if idx >= ENGINE_MAX_BUFF {
            longWordHelper.append(typingWord[0])
            for i in 0..<(ENGINE_MAX_BUFF - 1) { typingWord[i] = typingWord[i + 1] }
            setKeyData(ENGINE_MAX_BUFF - 1, keyCode, isCaps)
        } else {
            setKeyData(idx, keyCode, isCaps)
            idx += 1
        }
        if isSpellCheckingEnabled() && isCheckSpelling { checkSpelling() }
        if keyCode == KEY_D && idx - 2 >= 0 && isConsonant(chr(idx - 2)) {
            tempDisableKey = false
        }
    }

    func markMask(for data: UInt16) -> UInt32? {
        if isKeyS(data) { return MARK1_MASK }
        if isKeyF(data) { return MARK2_MASK }
        if isKeyR(data) { return MARK3_MASK }
        if isKeyX(data) { return MARK4_MASK }
        if isKeyJ(data) { return MARK5_MASK }
        return nil
    }

    func shouldAppendRawElongatedVowel(_ data: UInt16) -> Bool {
        guard idx > 0, !isConsonant(data), chr(idx - 1) == data else { return false }

        var runStart = idx - 1
        while runStart > 0 && chr(runStart - 1) == data { runStart -= 1 }
        let runLength = idx - runStart
        let trailing = typingWord[idx - 1]

        // Keep standard Telex ordering for cases like `these -> thế` and the
        // first half of the elongated-vowel cycle (`asaa`, `nhesee`):
        // when the syllable currently ends with a marked plain `a/e`, the next
        // key should still be allowed to form `â/ê` before elongated-vowel
        // logic takes over on the following repeat.
        if (data == KEY_A || data == KEY_E) &&
           runLength == 1 &&
           (trailing & MARK_MASK) != 0 &&
           (trailing & (TONE_MASK | TONEW_MASK)) == 0 {
            return false
        }

        for ii in runStart..<idx {
            guard (typingWord[ii] & MARK_MASK) != 0 else { continue }

            // O-family vowels need to preserve the full Telex cycle first:
            //   ọ + o -> ộ
            //   ộ + o -> ọo
            //   ọo + o -> ọoo
            if data == KEY_O {
                return runLength >= 2
            }

            // For the existing elongated-vowel behavior on a/e families, append raw
            // vowels immediately once the syllable already carries a Vietnamese mark.
            if data == KEY_A || data == KEY_E {
                return true
            }
        }

        // The loop above only scans the trailing vowel run (runStart..<idx).
        // When the initial portion contains a ư/ơ character that also carries a
        // tone mark — e.g. `ừa` where typingWord[0] = KEY_U|TONEW_MASK|MARK2_MASK —
        // the trailing `a` has no mark, so the loop exits without triggering elongation
        // and `wfa`+`aaa` misfires as `ùaaa` (loses the ư hook).
        // Fix: also scan 0..<runStart, but only fire when the character has BOTH a
        // tone mark (MARK_MASK != 0) AND the ư/ơ modifier (TONEW_MASK != 0), so that
        // a plain toned vowel like `ủ` (KEY_U|MARK3_MASK, no TONEW_MASK) is left
        // unaffected and `churaan` still reaches `aa→â` → `chuẩn`.
        if runStart > 0 && (data == KEY_A || data == KEY_E) {
            for ii in 0..<runStart
                where (typingWord[ii] & MARK_MASK) != 0 && (typingWord[ii] & TONEW_MASK) != 0 {
                return true
            }
        }

        return false
    }

    func tryExpandMarkedAOEElongation(_ data: UInt16, _ isCaps: Bool) -> Bool {
        guard (data == KEY_A || data == KEY_E), idx > 0, chr(idx - 1) == data else { return false }

        var runStart = idx - 1
        while runStart > 0 && chr(runStart - 1) == data { runStart -= 1 }
        guard idx - runStart == 1 else { return false }

        let trailing = typingWord[idx - 1]
        guard (trailing & MARK_MASK) != 0 else { return false }
        guard (trailing & TONE_MASK) != 0, (trailing & TONEW_MASK) == 0 else { return false }
        guard idx + 1 < ENGINE_MAX_BUFF else { return false }

        findAndCalculateVowel()
        let vowelStart = VSI
        let oldIdx = idx

        typingWord[idx - 1] &= ~TONE_MASK
        setKeyData(idx, data, isCaps)
        idx += 1
        setKeyData(idx, data, isCaps)
        idx += 1

        hCode = HookCodeState.willProcess.rawValue
        hExt = 0
        hBPC = oldIdx - vowelStart
        hNCC = idx - vowelStart

        var outIndex = 0
        for ii in stride(from: idx - 1, through: vowelStart, by: -1) {
            hData[outIndex] = get(typingWord[ii])
            outIndex += 1
        }

        isChanged = true
        return true
    }

    func tryInsertMarkForElongatedTrailingVowel(_ data: UInt16) -> Bool {
        guard let markMask = markMask(for: data), idx >= 3 else { return false }

        let tailVowel = chr(idx - 1)
        guard !isConsonant(tailVowel) else { return false }

        var tailStart = idx - 1
        while tailStart > 0 && chr(tailStart - 1) == tailVowel { tailStart -= 1 }
        guard idx - tailStart >= 2, tailStart > 0 else { return false }

        var existingTailMarkIndex = -1
        for ii in tailStart..<idx where (typingWord[ii] & MARK_MASK) != 0 {
            existingTailMarkIndex = ii
            break
        }

        if existingTailMarkIndex >= 0 {
            let isCancellingSameMark = (typingWord[existingTailMarkIndex] & markMask) != 0
            hCode = isCancellingSameMark ? HookCodeState.restore.rawValue : HookCodeState.willProcess.rawValue
            hExt = 0
            hBPC = idx - tailStart
            hNCC = hBPC

            for ii in tailStart..<idx {
                if ii == existingTailMarkIndex && !isCancellingSameMark {
                    typingWord[ii] &= ~MARK_MASK
                    typingWord[ii] |= markMask
                } else {
                    typingWord[ii] &= ~MARK_MASK
                }
            }

            for ii in stride(from: idx - 1, through: tailStart, by: -1) {
                hData[idx - 1 - ii] = get(typingWord[ii])
            }

            isChanged = true
            if isCancellingSameMark { tempDisableKey = true }
            return true
        }

        for ii in 0..<tailStart where (typingWord[ii] & MARK_MASK) != 0 {
            return false
        }

        let savedTypingWord = typingWord
        let savedIdx = idx
        let savedHCode = hCode
        let savedExt = hExt
        let savedBPC = hBPC
        let savedNCC = hNCC
        let savedHData = hData
        let savedIsChanged = isChanged
        let savedTempDisable = tempDisableKey
        let savedVowelCount = vowelCount
        let savedVSI = VSI
        let savedVEI = VEI
        let savedVWSM = VWSM

        idx = tailStart + 1
        insertMark(markMask, canModifyFlag: false)

        var applied = false
        for ii in 0..<idx where (typingWord[ii] & MARK_MASK) == markMask {
            applied = true
            break
        }

        if !applied {
            typingWord = savedTypingWord
            idx = savedIdx
            hCode = savedHCode
            hExt = savedExt
            hBPC = savedBPC
            hNCC = savedNCC
            hData = savedHData
            isChanged = savedIsChanged
            tempDisableKey = savedTempDisable
            vowelCount = savedVowelCount
            VSI = savedVSI
            VEI = savedVEI
            VWSM = savedVWSM
            return false
        }

        idx = savedIdx
        hCode = HookCodeState.willProcess.rawValue
        hExt = 0
        hBPC = savedIdx
        hNCC = savedIdx
        for ii in stride(from: savedIdx - 1, through: 0, by: -1) {
            hData[savedIdx - 1 - ii] = get(typingWord[ii])
        }
        isChanged = true
        tempDisableKey = savedTempDisable
        return true
    }

    func canFixVowelWithDiacriticsForElongatedMark(_ data: UInt16) -> Bool {
        guard markMask(for: data) != nil, idx >= 3 else { return false }

        let tailVowel = chr(idx - 1)
        guard !isConsonant(tailVowel) else { return false }

        var tailStart = idx - 1
        while tailStart > 0 && chr(tailStart - 1) == tailVowel { tailStart -= 1 }
        guard idx - tailStart >= 2, tailStart > 0 else { return false }

        for ii in 0..<idx where (typingWord[ii] & MARK_MASK) != 0 {
            return false
        }

        let savedIdx = idx
        idx = tailStart + 1
        let canFix = canFixVowelWithDiacriticsForMark()
        idx = savedIdx
        return canFix
    }

    func hasMarkedElongatedTrailingVowelForMark(_ data: UInt16) -> Bool {
        guard markMask(for: data) != nil, idx >= 3 else { return false }

        let tailVowel = chr(idx - 1)
        guard !isConsonant(tailVowel) else { return false }

        var tailStart = idx - 1
        while tailStart > 0 && chr(tailStart - 1) == tailVowel { tailStart -= 1 }
        guard idx - tailStart >= 2, tailStart > 0 else { return false }

        for ii in tailStart..<idx where (typingWord[ii] & MARK_MASK) != 0 {
            return true
        }
        return false
    }

    func insertState(_ keyCode: UInt16, _ isCaps: Bool) {
        if stateIdx >= ENGINE_MAX_BUFF {
            for i in 0..<(ENGINE_MAX_BUFF - 1) { keyStates[i] = keyStates[i + 1] }
            keyStates[ENGINE_MAX_BUFF - 1] = UInt32(keyCode) | (isCaps ? CAPS_MASK : 0)
            keyStatesAreComplete = false
        } else {
            keyStates[stateIdx] = UInt32(keyCode) | (isCaps ? CAPS_MASK : 0)
            stateIdx += 1
        }
    }

    /// The keys that type the word as it stands: every letter with its hat or
    /// hook, then the tone. After a letter is deleted, or an earlier word is
    /// picked up again, the keys really typed no longer match the text, and
    /// restoring them would bring back letters the user took out.
    func rebuildKeyStates() {
        stateIdx = 0
        keyStatesAreComplete = true
        let isVNI = runtimeInputTypeSnapshot == 1
        let word = typingWord.prefix(idx)
        let allCaps = word.count > 1 && word.allSatisfy { ($0 & CAPS_MASK) != 0 }
        var toneKey: UInt16?
        for value in word {
            let key = chrOf(value)
            let isCaps = (value & CAPS_MASK) != 0
            if (value & STANDALONE_MASK) != 0 && key == KEY_U && !isVNI {
                insertState(KEY_W, isCaps)
            } else {
                insertState(key, isCaps)
                if (value & TONE_MASK) != 0 {
                    insertState(isVNI ? (key == KEY_D ? KEY_9 : KEY_6) : key, allCaps && !isVNI)
                } else if (value & TONEW_MASK) != 0 {
                    insertState(isVNI ? (key == KEY_A ? KEY_8 : KEY_7) : KEY_W, allCaps && !isVNI)
                }
            }
            switch value & MARK_MASK {
            case MARK1_MASK: toneKey = isVNI ? KEY_1 : KEY_S
            case MARK2_MASK: toneKey = isVNI ? KEY_2 : KEY_F
            case MARK3_MASK: toneKey = isVNI ? KEY_3 : KEY_R
            case MARK4_MASK: toneKey = isVNI ? KEY_4 : KEY_X
            case MARK5_MASK: toneKey = isVNI ? KEY_5 : KEY_J
            default: break
            }
        }
        if let toneKey { insertState(toneKey, allCaps && !isVNI) }
    }

    /// What a shortcut is compared with: all that was typed since the last
    /// space, as it is on screen and as the keys were pressed ("\gets").
    func rebuildMacroKeys() {
        hMacroKey.removeAll()
        hMacroRawKey.removeAll()
        guard phtvRuntimeUseMacroEnabled() != 0, spaceCount == 0 else { return }
        var earlier: [UInt32] = []
        for state in typingStates.reversed() {
            guard let first = state.first, chrOf(first) != KEY_SPACE else { break }
            earlier.insert(contentsOf: state, at: 0)
        }
        hMacroKey = earlier + longWordHelper + typingWord.prefix(idx) + specialChar
        hMacroRawKey = earlier + longWordHelper + keyStates.prefix(stateIdx) + specialChar
    }

    func saveWord() {
        if hCode != HookCodeState.replaceMacro.rawValue {
            if idx > 0 {
                if !longWordHelper.isEmpty {
                    typingStatesData.removeAll()
                    for (i, v) in longWordHelper.enumerated() {
                        if i != 0 && i % ENGINE_MAX_BUFF == 0 {
                            typingStates.append(typingStatesData)
                            typingStatesData.removeAll()
                        }
                        typingStatesData.append(v)
                    }
                    typingStates.append(typingStatesData)
                    longWordHelper.removeAll()
                }
                typingStatesData.removeAll()
                for i in 0..<min(idx, typingWord.count) { typingStatesData.append(typingWord[i]) }
                typingStates.append(typingStatesData)
            }
        } else {
            typingStatesData.removeAll()
            for (i, v) in hMacroData.enumerated() {
                if i != 0 && i % ENGINE_MAX_BUFF == 0 {
                    typingStates.append(typingStatesData)
                    typingStatesData.removeAll()
                }
                typingStatesData.append(v)
            }
            typingStates.append(typingStatesData)
        }
    }

    func saveWord(_ keyCode: UInt32, _ count: Int) {
        typingStatesData.removeAll()
        for _ in 0..<count { typingStatesData.append(keyCode) }
        typingStates.append(typingStatesData)
    }

    func saveSpecialChar() {
        typingStatesData.removeAll()
        for v in specialChar { typingStatesData.append(v) }
        typingStates.append(typingStatesData)
        specialChar.removeAll()
    }

    func restoreLastTypingState() {
        guard !typingStates.isEmpty else { return }
        typingStatesData = typingStates.removeLast()
        guard !typingStatesData.isEmpty else { return }
        // Look at every character: a word can begin with a sign ("]giữa"),
        // and so can the text of a shortcut.
        if typingStatesData.allSatisfy({ $0 == UInt32(KEY_SPACE) }) {
            spaceCount = typingStatesData.count
            idx = 0
        } else if typingStatesData.allSatisfy({ $0 & ~(CAPS_MASK | CHAR_MASK) == 0 && kCharKeyCode.contains(chrOf($0)) }) {
            idx = 0
            specialChar = typingStatesData
            checkSpelling()
        } else {
            for i in 0..<typingStatesData.count { typingWord[i] = typingStatesData[i] }
            idx = typingStatesData.count
            rebuildKeyStates()
            if isSpellCheckingEnabled() {
                checkSpelling()
            } else {
                tempDisableKey = false
            }
        }
    }

    /// The word is finished: nothing typed next may change it. Only Backspace
    /// opens it again, from the history.
    private func closeWord() {
        idx = 0
        stateIdx = 0
        keyStatesAreComplete = true
        tempDisableKey = false
        longWordHelper.removeAll()
        hasHandledMacro = false
        hasHandleQuickConsonant = false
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
        upperCaseStatus = 0
        upperCaseNeedsSpaceConfirm = false
        upperCaseEllipsisContinuation = false
        snapshotUpperCaseFirstChar = UInt8(phtvRuntimeUpperCaseFirstCharEnabled())
    }

    /// Abandon composition when the destination changes. Unlike a delimiter,
    /// this must not produce auto-restore/macro output for the previous field.
    func resetInputSession() {
        startNewSession()
        hCode = HookCodeState.doNothing.rawValue
        hExt = 1
        hMacroKey.removeAll()
        hMacroRawKey.removeAll()
        hMacroData.removeAll()
        specialChar.removeAll()
        typingStates.removeAll()
        typingStatesData.removeAll()
        willTempOffEngine = false
        setSpellCheckingEnabled(useSpellCheckingBefore)
    }

    // MARK: - Spelling check (EngineSpellingCheck.inc)

    func checkSpelling(forceCheckVowel: Bool = false) {
        if idx == 0 {
            spellingOK = true; spellingVowelOK = true; tempDisableKey = false; return
        }
        spellingOK = false; spellingVowelOK = true
        spellingEndIndex = min(idx, ENGINE_MAX_BUFF)
        if spellingEndIndex > 0 && chr(spellingEndIndex - 1) == KEY_RIGHT_BRACKET {
            spellingEndIndex -= 1
        }

        if spellingEndIndex > 0 {
            let quickStart = phtvRuntimeQuickStartConsonantEnabled() != 0
            let quickEnd = phtvRuntimeQuickEndConsonantEnabled() != 0
            var j = 0
            if isConsonant(chr(0)) {
                var matched = false
                for row in runtimeConsonantRows {
                    spellingFlag = false
                    if spellingEndIndex < row.count { spellingFlag = true }
                    j = 0
                    while j < row.count {
                        let rc = row[j]
                        let noQuickStart = rc & ~(quickStart ? END_CONSONANT_MASK : 0)
                        if spellingEndIndex > j && noQuickStart != chr(j) {
                            spellingFlag = true; break
                        }
                        j += 1
                    }
                    if spellingFlag { continue }
                    matched = true; break
                }
                if !matched { j = spellingEndIndex }
            }

            if j == spellingEndIndex { spellingOK = true }

            var k = j
            VSI = k
            if k < spellingEndIndex {
                if k > 0 && k < spellingEndIndex - 1 && chr(VSI) == KEY_U && chr(VSI - 1) == KEY_Q {
                    k += 1; j = k; VSI = k
                } else if spellingEndIndex >= 3 && chr(0) == KEY_G && chr(1) == KEY_I && isConsonant(chr(2)) {
                    VSI = 1; k = 1; j = 1
                }
                var l = 0
                while l < 3 {
                    if k < spellingEndIndex && !isConsonant(chr(k)) { k += 1; VEI = k }
                    l += 1
                }
            }

            if k > j {
                spellingVowelOK = false
                if k - j > 1 && forceCheckVowel {
                    let vowelSet = vnVowelCombine[chr(j)] ?? []
                    var ii = 0
                    for pattern in vowelSet {
                        spellingFlag = false
                        for pi in 1..<pattern.count {
                            let idx2 = j + pi - 1
                            if idx2 < spellingEndIndex {
                                let expected = pattern[pi]
                                let actual = UInt32(chr(idx2)) | (typingWord[idx2] & TONEW_MASK) | (typingWord[idx2] & TONE_MASK)
                                if expected != actual { spellingFlag = true; break }
                            }
                        }
                        ii = pattern.count - 1
                        let hasEndConsonant = k < spellingEndIndex && pattern[0] == 0
                        let lastIsConsonant = (j + ii - 1 < spellingEndIndex) && isConsonant(chr(j + ii - 1))
                        if spellingFlag || hasEndConsonant || lastIsConsonant { continue }
                        spellingVowelOK = true; break
                    }
                } else if !isConsonant(chr(j)) {
                    spellingVowelOK = true
                }

                j = 0
                for row in vnEndConsonantTable {
                    spellingFlag = false
                    var jj = 0
                    while jj < row.count {
                        let rc = row[jj]
                        let noQuick = rc & ~(quickEnd ? END_CONSONANT_MASK : 0)
                        if spellingEndIndex > k + jj && noQuick != chr(k + jj) {
                            spellingFlag = true; break
                        }
                        jj += 1
                    }
                    if spellingFlag { continue }
                    if k + jj >= spellingEndIndex { spellingOK = true; break }
                    j = jj
                }

                if spellingOK {
                    if idx >= 3 && chr(idx - 1) == KEY_H && chr(idx - 2) == KEY_C {
                        let tw = typingWord[min(idx - 3, typingWord.count - 1)]
                        let okMark = (tw & MARK1_MASK) != 0 || (tw & MARK5_MASK) != 0 || (tw & MARK_MASK) == 0
                        if !okMark { spellingOK = false }
                    } else if idx >= 2 && chr(idx - 1) == KEY_T {
                        let tw = typingWord[min(idx - 2, typingWord.count - 1)]
                        let okMark = (tw & MARK1_MASK) != 0 || (tw & MARK5_MASK) != 0 || (tw & MARK_MASK) == 0
                        if !okMark { spellingOK = false }
                    }
                }
            }
        } else {
            spellingOK = true
        }
        tempDisableKey = !(spellingOK && spellingVowelOK)
    }

    // MARK: - Grammar check (EngineGrammarCheck.inc)

    func checkGrammar(deltaBackSpace: Int) {
        guard idx > 1 && idx < ENGINE_MAX_BUFF else { return }
        findAndCalculateVowel(forGrammar: true)
        guard vowelCount > 0 else { return }
        isCheckedGrammar = false
        let l = VSI

        if idx >= 3 {
            outer: for i in stride(from: idx - 1, through: 0, by: -1) {
                let c = chr(i)
                if c == KEY_N || c == KEY_C || c == KEY_I || c == KEY_M || c == KEY_P || c == KEY_T {
                    // "quới": the "u" belongs to "qu" and takes no hook.
                    if i - 2 >= 0 && chr(i - 1) == KEY_O && chr(i - 2) == KEY_U && chr(i - 3) != KEY_Q {
                        let tonewI1 = typingWord[i - 1] & TONEW_MASK
                        let tonewI2 = typingWord[i - 2] & TONEW_MASK
                        if tonewI1 ^ tonewI2 != 0 {
                            typingWord[i - 2] |= TONEW_MASK
                            typingWord[i - 1] |= TONEW_MASK
                            isCheckedGrammar = true
                            break outer
                        }
                    }
                }
            }
        }

        if idx >= 2 {
            for i in l...VEI {
                if (typingWord[i] & MARK_MASK) == 0 { continue }

                if skipGrammarMarkNormalizationOnce &&
                   i < VEI &&
                   (chr(VEI) == KEY_A || chr(VEI) == KEY_E || chr(VEI) == KEY_O) &&
                   (typingWord[VEI] & (TONE_MASK | TONEW_MASK)) != 0 {
                    skipGrammarMarkNormalizationOnce = false
                    break
                }

                let tailStart: Int = {
                    if VEI > VSI {
                        let tailVowel = chr(VEI)
                        var ts = VEI
                        while ts > VSI && chr(ts - 1) == tailVowel { ts -= 1 }
                        return ts
                    }
                    return VEI
                }()
                let tailLen = VEI - tailStart + 1
                if tailLen >= 2 && i <= tailStart { isCheckedGrammar = false; break }

                var isExtendedVowel = false
                if i < VEI && chr(i) == chr(i + 1) {
                    isExtendedVowel = true
                    for ci in (i + 1)...VEI where chr(ci) != chr(i) { isExtendedVowel = false; break }
                }
                if isExtendedVowel { isCheckedGrammar = false; break }

                let mark = typingWord[i] & MARK_MASK
                typingWord[i] &= ~MARK_MASK
                insertMark(mark, canModifyFlag: false)
                if i != VWSM { isCheckedGrammar = true }
                break
            }
        }

        skipGrammarMarkNormalizationOnce = false

        if isCheckedGrammar {
            if hCode == HookCodeState.doNothing.rawValue { hCode = HookCodeState.willProcess.rawValue }
            hBPC = 0
            for i in stride(from: idx - 1, through: l, by: -1) {
                hBPC += 1
                hData[idx - 1 - i] = get(typingWord[i])
            }
            hNCC = hBPC
            hBPC += deltaBackSpace
            hExt = 4
        }
    }

    // MARK: - Vowel operations (EngineVowelOps.inc)

    func findAndCalculateVowel(forGrammar: Bool = false) {
        vowelCount = 0; VSI = 0; VEI = 0
        var iii = idx - 1
        while iii >= 0 {
            if isConsonant(chr(iii)) {
                if vowelCount > 0 { break }
            } else {
                if vowelCount == 0 { VEI = iii }
                if !forGrammar {
                    if (iii - 1 >= 0 && chr(iii) == KEY_I && chr(iii - 1) == KEY_G) ||
                       (iii - 1 >= 0 && chr(iii) == KEY_U && chr(iii - 1) == KEY_Q) { break }
                }
                VSI = iii; vowelCount += 1
            }
            iii -= 1
        }
        if VSI - 1 >= 0 && chr(VSI) == KEY_U && chr(VSI - 1) == KEY_Q {
            VSI += 1; vowelCount -= 1
        }
    }

    func removeMark() {
        findAndCalculateVowel(forGrammar: true)
        isChanged = false
        // A word whose only vowel is the "u" of "qu" has VSI after VEI.
        let start = min(VSI, VEI)
        for i in start..<min(idx, VEI + 1) where (typingWord[i] & MARK_MASK) != 0 {
            typingWord[i] &= ~MARK_MASK; isChanged = true
        }
        if isChanged {
            hCode = HookCodeState.willProcess.rawValue; hBPC = 0
            for i in stride(from: idx - 1, through: start, by: -1) {
                hBPC += 1; hData[idx - 1 - i] = get(typingWord[i])
            }
            hNCC = hBPC
        } else {
            hCode = HookCodeState.doNothing.rawValue
        }
    }

    func canHasEndConsonant() -> Bool {
        let vo = vnVowelCombine[chr(VSI)] ?? []
        for pattern in vo {
            var kk = VSI
            var iii = 1
            while iii < pattern.count && kk < typingWord.count {
                let tw = typingWord[kk]
                if kk > VEI || (UInt32(chr(kk)) | (tw & TONE_MASK) | (tw & TONEW_MASK)) != pattern[iii] { break }
                kk += 1; iii += 1
            }
            if iii >= pattern.count { return pattern[0] == 1 }
        }
        return false
    }

    // MARK: - Mark handling vowel check (EngineMarkHandlingVowelCheck.inc)

    func canFixVowelWithDiacriticsForMark() -> Bool {
        let savedVowelCount = vowelCount, savedVSI = VSI, savedVEI = VEI
        findAndCalculateVowel()
        defer { vowelCount = savedVowelCount; VSI = savedVSI; VEI = savedVEI }
        guard vowelCount > 0 else { return false }
        guard let patterns = vnVowelCombine[chr(VSI)] else { return false }
        for pattern in patterns {
            let patternLen = pattern.count - 1
            if patternLen < vowelCount { continue }
            var match = true
            for pIdx in 0..<vowelCount {
                let expected = pattern[pIdx + 1]
                let expectedBase = UInt16(expected & CHAR_MASK)
                let currentBase = chr(VSI + pIdx)
                if currentBase != expectedBase { match = false; break }
                let expectedTone = expected & (TONE_MASK | TONEW_MASK)
                let currentTone = typingWord[VSI + pIdx] & (TONE_MASK | TONEW_MASK)
                if expectedTone == 0 {
                    if currentTone != 0 { match = false; break }
                } else {
                    if currentTone != 0 && currentTone != expectedTone { match = false; break }
                }
            }
            if match { return true }
        }
        return false
    }

    // MARK: - Character lookup (EngineCharacterLookup.inc)

    func checkCorrectVowel(_ charset: [[UInt16]], _ charsetIdx: Int, _ k: inout Int, _ markKey: UInt16) {
        if idx >= 2 && chr(idx - 1) == KEY_U && chr(idx - 2) == KEY_Q { isCorect = false; return }
        k = idx - 1
        let quickEnd = phtvRuntimeQuickEndConsonantEnabled() != 0
        let row = charset[charsetIdx]
        var j = row.count - 1
        while j >= 0 {
            let rc = row[j] & ~(quickEnd ? END_CONSONANT_MASK : 0)
            if rc != chr(k) { isCorect = false; return }
            k -= 1
            if k < 0 { break }
            j -= 1
        }
        if isCorect && row.count > 1 && (isKeyF(markKey) || isKeyX(markKey) || isKeyR(markKey)) {
            if row[1] == KEY_C || row[1] == KEY_T { isCorect = false; return }
            if row.count > 2 && row[2] == KEY_T { isCorect = false; return }
        }
        if isCorect && k >= 0 && k + 1 < min(idx, typingWord.count) {
            if chr(k) == chr(k + 1) &&
               (typingWord[k] & (TONE_MASK | TONEW_MASK)) == 0 &&
               (typingWord[k + 1] & (TONE_MASK | TONEW_MASK)) == 0 {
                if isMarkKey(markKey) && k + 2 < idx && chr(k) == chr(k + 2) {
                    // Allow triple vowels
                } else {
                    isCorect = false
                }
            }
        }
    }

    func getCharacterCode(_ data: UInt32) -> UInt32 {
        let ct = Int(runtimeCodeTableSnapshot)
        capsElem = (data & CAPS_MASK) != 0 ? 0 : 1
        keyVal = Int(data & CHAR_MASK)
        let codeTable = vnCodeTable
        guard ct < codeTable.count else { return data }
        let table = codeTable[ct]

        if (data & MARK_MASK) != 0 {
            markElem = -2
            switch data & MARK_MASK {
            case MARK1_MASK: markElem = 0
            case MARK2_MASK: markElem = 2
            case MARK3_MASK: markElem = 4
            case MARK4_MASK: markElem = 6
            case MARK5_MASK: markElem = 8
            default: break
            }
            markElem += capsElem
            switch UInt16(keyVal) {
            case KEY_A, KEY_O, KEY_U, KEY_E:
                if (data & TONE_MASK) == 0 && (data & TONEW_MASK) == 0 { markElem += 4 }
            default: break
            }
            var lookupKey = UInt32(keyVal)
            if (data & TONE_MASK) != 0 { lookupKey |= TONE_MASK }
            else if (data & TONEW_MASK) != 0 { lookupKey |= TONEW_MASK }
            guard let vals = table[lookupKey], markElem >= 0 && markElem < vals.count else { return data }
            return UInt32(vals[markElem]) | CHAR_CODE_MASK
        } else {
            let lookupKey = UInt32(keyVal)
            guard let vals = table[lookupKey] else { return data }
            if (data & TONE_MASK) != 0 {
                guard capsElem < vals.count else { return data }
                return UInt32(vals[capsElem]) | CHAR_CODE_MASK
            } else if (data & TONEW_MASK) != 0 {
                guard capsElem + 2 < vals.count else { return data }
                return UInt32(vals[capsElem + 2]) | CHAR_CODE_MASK
            } else {
                return data
            }
        }
    }

    // MARK: - Modern mark (EngineMarkHandlingModernMark.inc)

    func handleModernMark() {
        let originalVEI = VEI, originalVowelCount = vowelCount
        var adjustedTrailing = false, preferLastRepeat = false
        if vowelCount >= 2 {
            let tailVowel = chr(VEI)
            var tailStart = VEI
            while tailStart > VSI && chr(tailStart - 1) == tailVowel { tailStart -= 1 }
            if VEI - tailStart + 1 >= 2 {
                var runHasDiacritic = false
                for id in tailStart...VEI {
                    if (typingWord[id] & (TONE_MASK | TONEW_MASK)) != 0 { runHasDiacritic = true; break }
                }
                if !runHasDiacritic && tailVowel == KEY_O && tailStart == VSI {
                    preferLastRepeat = true
                } else {
                    VEI = tailStart; vowelCount = 0
                    for id in VSI...VEI where !isConsonant(chr(id)) { vowelCount += 1 }
                    adjustedTrailing = true
                }
            }
        }

        VWSM = VEI; hBPC = idx - VEI

        // Three vowels take the tone in the middle: "ngoáo", "khuỷu", "nguều".
        // Only "uyê" takes it on the last one.
        if vowelCount == 3 && !(chr(VSI) == KEY_U && chr(VSI+1) == KEY_Y && chr(VSI+2) == KEY_E) {
            VWSM = VSI + 1; hBPC = idx - VWSM
        } else if vowelCount >= 2 && chr(VEI) == KEY_Y {
            if vowelCount == 2 && chr(VSI) == KEY_U && chr(VSI + 1) == KEY_Y {
                VWSM = VEI; hBPC = idx - VWSM
            } else {
                var lastNonY = VEI
                while lastNonY >= VSI && chr(lastNonY) == KEY_Y { lastNonY -= 1 }
                if lastNonY >= VSI { VWSM = lastNonY; hBPC = idx - VWSM }
            }
        } else if (chr(VSI) == KEY_O && chr(VSI+1) == KEY_I) ||
                  (chr(VSI) == KEY_A && chr(VSI+1) == KEY_I) ||
                  (chr(VSI) == KEY_U && chr(VSI+1) == KEY_I) {
            VWSM = VSI; hBPC = idx - VWSM
        } else if VEI - 1 >= VSI && chr(VEI-1) == KEY_A && chr(VEI) == KEY_Y {
            VWSM = VEI - 1; hBPC = (idx - VEI) + 1
        } else if chr(VSI) == KEY_U && chr(VSI+1) == KEY_O {
            VWSM = VSI + 1; hBPC = idx - VWSM
        } else if VSI + 1 <= VEI && (chr(VSI+1) == KEY_O || chr(VSI+1) == KEY_U) {
            VWSM = VEI - 1; hBPC = (idx - VEI) + 1
        } else if chr(VSI) == KEY_O || chr(VSI) == KEY_U {
            VWSM = VEI; hBPC = idx - VEI
        }

        if VSI + 1 <= VEI {
            let tw1 = typingWord[VSI + 1]
            let condition31 =
                (chr(VSI) == KEY_I && (tw1 & (UInt32(KEY_E) | TONE_MASK)) != 0) ||
                (chr(VSI) == KEY_Y && (tw1 & (UInt32(KEY_E) | TONE_MASK)) != 0) ||
                (chr(VSI) == KEY_U && typingWord[VSI + 1] == (UInt32(KEY_O) | TONE_MASK)) ||
                ((typingWord[VSI] == (UInt32(KEY_U) | TONEW_MASK)) && (typingWord[VSI + 1] == (UInt32(KEY_O) | TONEW_MASK)))

            if condition31 {
                var forceSecond = false
                if (chr(VSI) == KEY_I || chr(VSI) == KEY_Y) && chr(VSI + 1) == KEY_E && (tw1 & TONE_MASK) != 0 { forceSecond = true }
                else if chr(VSI) == KEY_U && chr(VSI + 1) == KEY_O && (tw1 & TONE_MASK) != 0 { forceSecond = true }
                else if (typingWord[VSI] & TONEW_MASK) != 0 && (tw1 & TONEW_MASK) != 0 && chr(VSI) == KEY_U && chr(VSI + 1) == KEY_O { forceSecond = true }

                if forceSecond {
                    VWSM = VSI + 1; hBPC = idx - VWSM
                } else if VSI + 2 < idx {
                    let c2 = chr(VSI + 2)
                    if c2 == KEY_P || c2 == KEY_T || c2 == KEY_M || c2 == KEY_N ||
                       c2 == KEY_O || c2 == KEY_U || c2 == KEY_I || c2 == KEY_C {
                        VWSM = VSI + 1; hBPC = idx - VWSM
                    } else {
                        VWSM = VSI; hBPC = idx - VWSM
                    }
                } else {
                    VWSM = VSI; hBPC = idx - VWSM
                }
            }
        }

        if vowelCount == 2 {
            if ((chr(VSI) == KEY_I) && (chr(VSI+1) == KEY_A)) ||
               ((chr(VSI) == KEY_I) && (chr(VSI+1) == KEY_U)) ||
               ((chr(VSI) == KEY_I) && (chr(VSI+1) == KEY_O)) {
                if VSI == 0 || chr(VSI - 1) != KEY_G {
                    VWSM = VSI; hBPC = idx - VWSM
                } else {
                    VWSM = VSI + 1; hBPC = idx - VWSM
                }
            } else if chr(VSI) == KEY_U && chr(VSI+1) == KEY_A {
                if VSI == 0 || chr(VSI - 1) != KEY_Q {
                    if VEI + 1 >= idx || !canHasEndConsonant() {
                        VWSM = VSI; hBPC = idx - VWSM
                    }
                } else {
                    VWSM = VSI + 1; hBPC = idx - VWSM
                }
            } else if chr(VSI) == KEY_O && chr(VSI+1) == KEY_O {
                VWSM = VEI; hBPC = idx - VWSM
            }
        }

        if preferLastRepeat { VWSM = originalVEI; hBPC = idx - VWSM }
        if adjustedTrailing { VEI = originalVEI; vowelCount = originalVowelCount }
    }

    // MARK: - Old mark (EngineMarkHandlingOldMark.inc)

    func handleOldMark() {
        let originalVEI = VEI, originalVowelCount = vowelCount
        var adjustedTrailing = false
        if vowelCount >= 2 {
            let tailVowel = chr(VEI)
            var tailStart = VEI
            while tailStart > VSI && chr(tailStart - 1) == tailVowel { tailStart -= 1 }
            if VEI - tailStart + 1 >= 2 {
                VEI = tailStart; vowelCount = 0
                for id in VSI...VEI where !isConsonant(chr(id)) { vowelCount += 1 }
                adjustedTrailing = true
            }
        }

        if vowelCount == 0 && chr(VEI) == KEY_I { VWSM = VEI } else { VWSM = VSI }
        hBPC = idx - VWSM

        if vowelCount == 3 || (VEI + 1 < idx && isConsonant(chr(VEI + 1)) && canHasEndConsonant()) {
            VWSM = VSI + 1; hBPC = idx - VWSM
        }

        for ii in VSI...VEI {
            if (chr(ii) == KEY_E && (typingWord[ii] & TONE_MASK) != 0) ||
               (chr(ii) == KEY_O && (typingWord[ii] & TONEW_MASK) != 0) {
                VWSM = ii; hBPC = idx - VWSM; break
            }
        }

        hNCC = hBPC
        if adjustedTrailing { VEI = originalVEI; vowelCount = originalVowelCount }
    }

    // MARK: - Insert mark (EngineMarkHandlingOldMark.inc)

    func insertMark(_ markMask: UInt32, canModifyFlag: Bool = true) {
        vowelCount = 0
        if canModifyFlag { hCode = HookCodeState.willProcess.rawValue }
        hBPC = 0; hNCC = 0
        findAndCalculateVowel()
        VWSM = 0

        if vowelCount <= 1 {
            // "gi" and "qu" inside a word leave the start of the vowel unset.
            if vowelCount == 0 { VSI = VEI }
            VWSM = VEI; hBPC = idx - VEI
        } else {
            if phtvRuntimeUseModernOrthographyEnabled() == 0 { handleOldMark() } else { handleModernMark() }
            if (typingWord[VEI] & TONE_MASK) != 0 || (typingWord[VEI] & TONEW_MASK) != 0 {
                VWSM = VEI
            }
        }

        let kk0 = idx - 1 - VSI
        var kk = kk0
        if (typingWord[VWSM] & markMask) != 0 {
            typingWord[VWSM] &= ~MARK_MASK
            if canModifyFlag { hCode = HookCodeState.restore.rawValue }
            kk = kk0
            for ii in VSI..<idx {
                typingWord[ii] &= ~MARK_MASK
                hData[kk] = get(typingWord[ii])
                kk -= 1
            }
            tempDisableKey = true
        } else {
            typingWord[VWSM] &= ~MARK_MASK
            typingWord[VWSM] |= markMask
            kk = kk0
            for ii in VSI..<idx {
                if ii != VWSM { typingWord[ii] &= ~MARK_MASK }
                hData[kk] = get(typingWord[ii])
                kk -= 1
            }
            hBPC = idx - VSI
        }
        hNCC = hBPC
    }

    // MARK: - Insert D (EngineMarkHandlingInsertD.inc)

    /// The word is a "d" and a whole rime, so a "d" typed last makes it "đ"
    /// whatever the rime is: "duynhd", "điếng" as "diengsde".
    private var takesLateD: Bool {
        guard idx > 1, typingWord[0] & ~CAPS_MASK == UInt32(KEY_D) else { return false }
        return PHTVVietnameseSyllable.bareRimes.contains(lowercaseText((1..<idx).map { chr($0) }))
    }

    private func lowercaseText(_ keys: [UInt16]) -> String {
        String(decoding: keys.map { EngineMacroKeyMap.character(for: UInt32($0)) }, as: UTF16.self)
    }

    func insertD(_ data: UInt16, _ isCaps: Bool) {
        hCode = HookCodeState.willProcess.rawValue; hBPC = 0
        var ii = idx - 1
        while ii >= 0 {
            hBPC += 1
            if chr(ii) == KEY_D {
                if (typingWord[ii] & TONE_MASK) != 0 {
                    hCode = HookCodeState.restore.rawValue
                    typingWord[ii] &= ~TONE_MASK
                    hData[idx - 1 - ii] = get(typingWord[ii])
                    tempDisableKey = true
                } else {
                    typingWord[ii] |= TONE_MASK
                    hData[idx - 1 - ii] = get(typingWord[ii])
                }
                break
            } else {
                hData[idx - 1 - ii] = get(typingWord[ii])
            }
            ii -= 1
        }
        hNCC = hBPC
    }

    // MARK: - Insert AOE (EngineMarkHandlingInsertAOE.inc)

    func insertAOE(_ data: UInt16, _ isCaps: Bool) {
        findAndCalculateVowel()
        let shouldPreserveEarlierMarkedVowelForCycle =
            VEI == idx - 1 &&
            chr(idx - 1) == data &&
            (typingWord[idx - 1] & (MARK_MASK | TONE_MASK | TONEW_MASK)) == 0 &&
            // "uê", "iê" and "uô" are rimes of their own and take the tone.
            (data == KEY_A || (data == KEY_E && chr(idx - 2) == KEY_O)) &&
            (VSI..<(idx - 1)).contains { (typingWord[$0] & MARK_MASK) != 0 }
        for ii in VSI...VEI { removeHook(at: ii) }
        hCode = HookCodeState.willProcess.rawValue; hBPC = 0
        var ii = idx - 1
        while ii >= 0 {
            hBPC += 1
            if chr(ii) == data {
                if (typingWord[ii] & TONE_MASK) != 0 {
                    hCode = HookCodeState.restore.rawValue
                    typingWord[ii] &= ~TONE_MASK
                    hData[idx - 1 - ii] = get(typingWord[ii])
                    if data != KEY_O { tempDisableKey = true }
                } else {
                    typingWord[ii] |= TONE_MASK
                    if !isKeyD(data) { typingWord[ii] &= ~TONEW_MASK }
                    if shouldPreserveEarlierMarkedVowelForCycle && ii == idx - 1 {
                        skipGrammarMarkNormalizationOnce = true
                    }
                    hData[idx - 1 - ii] = get(typingWord[ii])
                }
                break
            } else {
                hData[idx - 1 - ii] = get(typingWord[ii])
            }
            ii -= 1
        }
        hNCC = hBPC
    }

    // MARK: - Insert W (EngineMarkHandlingInsertW.inc)

    /// Undoes the hook of one letter. A "w" typed on its own became "ư", so it
    /// turns back into "w", not into a "u" nobody typed.
    private func removeHook(at index: Int) {
        if (typingWord[index] & STANDALONE_MASK) != 0 && chr(index) == KEY_U {
            typingWord[index] = UInt32(KEY_W) | (typingWord[index] & CAPS_MASK)
        } else {
            typingWord[index] &= ~(TONEW_MASK | STANDALONE_MASK)
        }
    }

    func insertW(_ data: UInt16, _ isCaps: Bool) {
        isRestoredW = false
        findAndCalculateVowel()
        for ii in VSI...VEI { typingWord[ii] &= ~TONE_MASK }

        if vowelCount > 1 {
            hBPC = idx - VSI; hNCC = hBPC
            let both = (typingWord[VSI] & TONEW_MASK) != 0 && (typingWord[VSI + 1] & TONEW_MASK) != 0
            let withI = (typingWord[VSI] & TONEW_MASK) != 0 && chr(VSI + 1) == KEY_I
            let withA = (typingWord[VSI] & TONEW_MASK) != 0 && chr(VSI + 1) == KEY_A
            if both || withI || withA {
                hCode = HookCodeState.restore.rawValue
                for ii in VSI..<idx {
                    removeHook(at: ii)
                    hData[idx - 1 - ii] = get(typingWord[ii])
                }
                isRestoredW = true; tempDisableKey = true
            } else {
                hCode = HookCodeState.willProcess.rawValue
                var shouldRestore = false
                if chr(VSI) == KEY_U && chr(VSI + 1) == KEY_O {
                    let isThu = VSI - 2 >= 0 && typingWord[VSI - 2] == UInt32(KEY_T) && typingWord[VSI - 1] == UInt32(KEY_H)
                    let isQuo = VSI - 1 >= 0 && typingWord[VSI - 1] == UInt32(KEY_Q)
                    if isThu {
                        if (typingWord[VSI + 1] & TONEW_MASK) != 0 { shouldRestore = true }
                        else {
                            typingWord[VSI + 1] |= TONEW_MASK
                            if VSI + 2 < idx && chr(VSI + 2) == KEY_N { typingWord[VSI] |= TONEW_MASK }
                        }
                    } else if isQuo {
                        if (typingWord[VSI + 1] & TONEW_MASK) != 0 { shouldRestore = true }
                        else { typingWord[VSI + 1] |= TONEW_MASK }
                    } else {
                        if (typingWord[VSI] & TONEW_MASK) != 0 && (typingWord[VSI + 1] & TONEW_MASK) == 0 {
                            typingWord[VSI + 1] |= TONEW_MASK
                        } else if (typingWord[VSI] & TONEW_MASK) != 0 || (typingWord[VSI + 1] & TONEW_MASK) != 0 {
                            shouldRestore = true
                        } else {
                            typingWord[VSI] |= TONEW_MASK; typingWord[VSI + 1] |= TONEW_MASK
                        }
                    }
                } else if (chr(VSI) == KEY_U && chr(VSI + 1) == KEY_A) ||
                          (chr(VSI) == KEY_U && chr(VSI + 1) == KEY_I) ||
                          (chr(VSI) == KEY_U && chr(VSI + 1) == KEY_U) ||
                          (chr(VSI) == KEY_O && chr(VSI + 1) == KEY_I) {
                    if (typingWord[VSI] & TONEW_MASK) != 0 { shouldRestore = true }
                    else { typingWord[VSI] |= TONEW_MASK }
                } else if (chr(VSI) == KEY_I && chr(VSI + 1) == KEY_O) ||
                          (chr(VSI) == KEY_O && chr(VSI + 1) == KEY_A) {
                    if (typingWord[VSI + 1] & TONEW_MASK) != 0 { shouldRestore = true }
                    else { typingWord[VSI + 1] |= TONEW_MASK }
                } else {
                    tempDisableKey = true; isChanged = false; hCode = HookCodeState.doNothing.rawValue
                }
                if shouldRestore {
                    hCode = HookCodeState.restore.rawValue
                    for ii in VSI..<idx {
                        removeHook(at: ii)
                        hData[idx - 1 - ii] = get(typingWord[ii])
                    }
                    isRestoredW = true; tempDisableKey = true
                } else if hCode == HookCodeState.willProcess.rawValue {
                    for ii in VSI..<idx { hData[idx - 1 - ii] = get(typingWord[ii]) }
                }
            }
            return
        }

        hCode = HookCodeState.willProcess.rawValue; hBPC = 0
        var ii = idx - 1
        while ii >= 0 {
            if ii < VSI { break }
            hBPC += 1
            switch chr(ii) {
            case KEY_A, KEY_U, KEY_O:
                if (typingWord[ii] & TONEW_MASK) != 0 {
                    if (typingWord[ii] & STANDALONE_MASK) != 0 {
                        hCode = HookCodeState.willProcess.rawValue
                        if chr(ii) == KEY_U {
                            typingWord[ii] = UInt32(KEY_W) | ((typingWord[ii] & CAPS_MASK) != 0 ? CAPS_MASK : 0)
                        } else if chr(ii) == KEY_O {
                            hCode = HookCodeState.restore.rawValue
                            typingWord[ii] = UInt32(KEY_O) | ((typingWord[ii] & CAPS_MASK) != 0 ? CAPS_MASK : 0)
                            isRestoredW = true
                        }
                        hData[idx - 1 - ii] = get(typingWord[ii])
                    } else {
                        hCode = HookCodeState.restore.rawValue
                        typingWord[ii] &= ~TONEW_MASK
                        hData[idx - 1 - ii] = get(typingWord[ii])
                        isRestoredW = true
                    }
                    tempDisableKey = true
                } else {
                    typingWord[ii] |= TONEW_MASK; typingWord[ii] &= ~TONE_MASK
                    hData[idx - 1 - ii] = get(typingWord[ii])
                }
            default:
                hData[idx - 1 - ii] = get(typingWord[ii])
            }
            ii -= 1
        }
        hNCC = hBPC
    }

    // MARK: - Standalone and caps (EngineStandaloneAndCaps.inc)

    func reverseLastStandaloneChar(_ keyCode: UInt32, _ isCaps: Bool) {
        hCode = HookCodeState.willProcess.rawValue
        hBPC = 0; hNCC = 1; hExt = 4
        typingWord[idx - 1] = keyCode | TONEW_MASK | STANDALONE_MASK | (isCaps ? CAPS_MASK : 0)
        hData[0] = get(typingWord[idx - 1])
    }

    func checkForStandaloneChar(_ data: UInt16, _ isCaps: Bool, _ keyWillReverse: UInt16) {
        if idx > 0 && chr(idx - 1) == keyWillReverse && (typingWord[idx - 1] & TONEW_MASK) != 0 {
            hCode = HookCodeState.willProcess.rawValue
            hBPC = 1; hNCC = 1
            typingWord[idx - 1] = UInt32(data) | (isCaps ? CAPS_MASK : 0)
            hData[0] = get(typingWord[idx - 1])
            return
        }
        if idx > 0 && chr(idx - 1) == KEY_U && keyWillReverse == KEY_O {
            insertKey(keyWillReverse, isCaps)
            reverseLastStandaloneChar(UInt32(keyWillReverse), isCaps)
            return
        }
        if idx == 0 {
            insertKey(data, isCaps, false)
            reverseLastStandaloneChar(UInt32(keyWillReverse), isCaps)
            return
        } else if idx == 1 {
            if vnStandaloneWBad.contains(chr(0)) {
                insertKey(data, isCaps)
                return
            }
            insertKey(data, isCaps, false)
            reverseLastStandaloneChar(UInt32(keyWillReverse), isCaps)
            return
        } else if idx == 2 {
            for pattern in vnDoubleWAllowed {
                if chr(0) == pattern[0] && chr(1) == pattern[1] {
                    insertKey(data, isCaps, false)
                    reverseLastStandaloneChar(UInt32(keyWillReverse), isCaps)
                    return
                }
            }
            insertKey(data, isCaps)
            return
        }
        insertKey(data, isCaps)
    }

    func upperCaseFirstCharacter() {
        if (typingWord[0] & CAPS_MASK) == 0 {
            // A raw native Text Replacement prefix is already on screen when
            // its word gets capitalized one key later: keep the deletion the
            // engine planned for it (issue #240).
            let plannedBackspaces = hCode == HookCodeState.willProcess.rawValue ? hBPC : 0
            hCode = HookCodeState.willProcess.rawValue
            hBPC = plannedBackspaces; hNCC = 1
            typingWord[0] |= CAPS_MASK
            hData[0] = get(typingWord[0])
            upperCaseStatus = 0
        }
    }

    // MARK: - Main key handling (EngineMainKeyHandling.inc)

    func handleMainKey(_ data: UInt16, _ isCaps: Bool) {
        if isKeyZ(data) {
            removeMark()
            // No tone to remove: an ordinary letter (or digit).
            if !isChanged { insertKey(data, isCaps) }
            return
        }

        if data == KEY_LEFT_BRACKET { checkForStandaloneChar(data, isCaps, KEY_O); return }
        if data == KEY_RIGHT_BRACKET { checkForStandaloneChar(data, isCaps, KEY_U); return }

        if isKeyD(data) {
            isCorect = false; isChanged = false
            var k = idx
            for (i, row) in vnConsonantD.enumerated() {
                if idx < row.count { continue }
                isCorect = true
                checkCorrectVowel(vnConsonantD, i, &k, data)
                if !isCorect && idx - 2 >= 0 && chr(idx - 1) == KEY_D && isConsonant(chr(idx - 2)) { isCorect = true }
                if isCorect { isChanged = true; insertD(data, isCaps); break }
            }
            if !isChanged {
                if takesLateD { insertD(data, isCaps) } else { insertKey(data, isCaps) }
            }
            return
        }

        if isMarkKey(data) {
            if idx >= 2 && chr(idx - 1) == KEY_U && chr(idx - 2) == KEY_U &&
               (typingWord[idx - 2] & TONEW_MASK) != 0 && (typingWord[idx - 1] & TONEW_MASK) == 0 {
                typingWord[idx - 2] &= ~MARK_MASK
                if isKeyS(data) { typingWord[idx - 2] |= MARK1_MASK }
                else if isKeyF(data) { typingWord[idx - 2] |= MARK2_MASK }
                else if isKeyR(data) { typingWord[idx - 2] |= MARK3_MASK }
                else if isKeyX(data) { typingWord[idx - 2] |= MARK4_MASK }
                else if isKeyJ(data) { typingWord[idx - 2] |= MARK5_MASK }
                hCode = HookCodeState.willProcess.rawValue; hBPC = 0
                for ii in stride(from: idx - 1, through: 0, by: -1) { hBPC += 1; hData[idx - 1 - ii] = get(typingWord[ii]) }
                hNCC = hBPC; return
            }
            for (_, patterns) in vnVowelForMark {
                isCorect = false; isChanged = false
                var k = idx
                for (l, row) in patterns.enumerated() {
                    if idx < row.count { continue }
                    isCorect = true
                    checkCorrectVowel(patterns, l, &k, data)
                    if isCorect {
                        isChanged = true
                        if isKeyS(data) { insertMark(MARK1_MASK) }
                        else if isKeyF(data) { insertMark(MARK2_MASK) }
                        else if isKeyR(data) { insertMark(MARK3_MASK) }
                        else if isKeyX(data) { insertMark(MARK4_MASK) }
                        else if isKeyJ(data) { insertMark(MARK5_MASK) }
                        break
                    }
                }
                if isCorect { break }
            }
            if !isChanged {
                if tryInsertMarkForElongatedTrailingVowel(data) {
                    return
                }
                var markIndex = -1
                for ii in stride(from: idx - 1, through: 0, by: -1) where (typingWord[ii] & TONEW_MASK) != 0 {
                    markIndex = ii
                    break
                }
                if markIndex >= 0 {
                    typingWord[markIndex] &= ~MARK_MASK
                    if isKeyS(data) { typingWord[markIndex] |= MARK1_MASK }
                    else if isKeyF(data) { typingWord[markIndex] |= MARK2_MASK }
                    else if isKeyR(data) { typingWord[markIndex] |= MARK3_MASK }
                    else if isKeyX(data) { typingWord[markIndex] |= MARK4_MASK }
                    else if isKeyJ(data) { typingWord[markIndex] |= MARK5_MASK }
                    hCode = HookCodeState.willProcess.rawValue
                    hBPC = 0
                    for ii in stride(from: idx - 1, through: 0, by: -1) {
                        hBPC += 1
                        hData[idx - 1 - ii] = get(typingWord[ii])
                    }
                    hNCC = hBPC
                } else {
                    insertKey(data, isCaps)
                }
            }
            return
        }

        if tryExpandMarkedAOEElongation(data, isCaps) {
            return
        }

        if shouldAppendRawElongatedVowel(data) {
            insertKey(data, isCaps)
            return
        }

        if runtimeInputTypeSnapshot == 1 { // VNI
            for i in stride(from: idx - 1, through: 0, by: -1) {
                let c = chr(i)
                if c == KEY_O || c == KEY_A || c == KEY_E { VEI = i; break }
            }
        }

        keyForAEO = runtimeInputTypeSnapshot != 1 ? data :
            (data == KEY_7 || data == KEY_8 ? KEY_W : (data == KEY_6 ? chr(VEI) : data))

        guard let charset = vnVowelPatterns[keyForAEO] else {
            if data == KEY_W && runtimeInputTypeSnapshot != 2 {
                checkForStandaloneChar(data, isCaps, KEY_U)
            } else {
                insertKey(data, isCaps)
            }
            return
        }

        isCorect = false; isChanged = false
        var k = idx
        for (i, row) in charset.enumerated() {
            if idx < row.count { continue }
            isCorect = true
            checkCorrectVowel(charset, i, &k, data)
            if isCorect {
                isChanged = true
                if isKeyDouble(data) {
                    insertAOE(keyForAEO, isCaps)
                } else if isKeyW(data) {
                    if runtimeInputTypeSnapshot == 1 {
                        for j in stride(from: idx - 1, through: 0, by: -1) {
                            let c = chr(j)
                            if c == KEY_O || c == KEY_U || c == KEY_A || c == KEY_E { VEI = j; break }
                        }
                        let cond7 = data == KEY_7 && chr(VEI) == KEY_A && (VEI - 1 >= 0 ? chr(VEI - 1) != KEY_U : true)
                        let cond8 = data == KEY_8 && (chr(VEI) == KEY_O || chr(VEI) == KEY_U)
                        if cond7 || cond8 { isChanged = false; break }
                    }
                    insertW(keyForAEO, isCaps)
                }
                break
            }
        }
        if !isChanged {
            if data == KEY_W && runtimeInputTypeSnapshot != 2 {
                checkForStandaloneChar(data, isCaps, KEY_U)
            } else {
                insertKey(data, isCaps)
            }
        }
    }

    // MARK: - Restore operations (EngineRestoreOps.inc)

    func handleQuickTelex(_ data: UInt16, _ isCaps: Bool) {
        guard let qt = vnQuickTelex[UInt32(data)] else { return }
        hasQuickTelexExpansionInSession = true
        // The first key of the pair is on screen already, with its own case.
        hCode = HookCodeState.willProcess.rawValue
        hBPC = 0; hNCC = 1; hExt = 4
        hData[0] = UInt32(qt[1]) | (isCaps ? CAPS_MASK : 0)
        insertKey(qt[1], isCaps, false)
    }

    func recordQuickTelexMacroKey(_ data: UInt16, _ isCaps: Bool) {
        guard phtvRuntimeUseMacroEnabled() != 0,
              let expansion = vnQuickTelex[UInt32(data)] else { return }

        let capsMask = isCaps ? CAPS_MASK : 0
        // The transformed macro key mirrors the characters visible in the
        // destination app, while the raw key preserves the shortcut the user
        // actually typed. If the raw shortcut matches, hMacroKey.count is also
        // the exact number of visible characters the hook must replace.
        hMacroKey.append(UInt32(expansion[1]) | capsMask)
        hMacroRawKey.append(UInt32(data) | capsMask)
    }

    func restoreToRawKeys() -> Bool {
        guard canRestoreRawKeys else { return false }
        var hasTransforms = false
        for ii in 0..<idx where (typingWord[ii] & (MARK_MASK | TONE_MASK | TONEW_MASK | STANDALONE_MASK)) != 0 {
            hasTransforms = true; break
        }
        guard hasTransforms else { return false }
        hCode = HookCodeState.restore.rawValue
        hBPC = idx; hNCC = stateIdx
        // Carry over caps from the (possibly transformed) typingWord BEFORE we
        // overwrite typingWord with raw keyStates. Telex transforms occasionally
        // re-emit the leading character (e.g. after tone application on the
        // following vowel) and the original caps bit needs to survive the
        // round-trip back to ASCII so `Fix` + Esc round-trips to `Fix` and
        // `Career` (with the #175 hook) keeps the leading capital.
        var capsByPosition = [Bool](repeating: false, count: stateIdx)
        for i in 0..<min(stateIdx, idx) where (typingWord[i] & CAPS_MASK) != 0 {
            capsByPosition[i] = true
        }
        for i in 0..<stateIdx {
            var rawKey = keyStates[i]
            if capsByPosition[i] {
                rawKey |= CAPS_MASK
            }
            typingWord[i] = rawKey
            hData[stateIdx - 1 - i] = rawKey
        }
        idx = stateIdx
        rebuildMacroKeys()
        return true
    }

    // MARK: - Quick consonant (EngineQuickConsonant.inc)

    func checkQuickConsonant() -> Bool {
        // Both consonants written out must still fit in the buffer.
        guard idx > 1, idx + 2 <= ENGINE_MAX_BUFF, longWordHelper.isEmpty else { return false }
        let quickStart = phtvRuntimeQuickStartConsonantEnabled() != 0
        let quickEnd = phtvRuntimeQuickEndConsonantEnabled() != 0
        var l = 0
        if idx > 0 {
            if quickStart, let qsc = vnQuickStartConsonant[chr(0)] {
                hCode = HookCodeState.restore.rawValue
                hBPC = idx; hNCC = idx + 1
                if idx < ENGINE_MAX_BUFF - 1 { idx += 1 }
                for i in stride(from: idx - 1, through: 2, by: -1) { typingWord[i] = typingWord[i - 1] }
                typingWord[1] = UInt32(qsc[1]) | ((typingWord[0] & CAPS_MASK) != 0 && (typingWord[2] & CAPS_MASK) != 0 ? CAPS_MASK : 0)
                typingWord[0] = UInt32(qsc[0]) | ((typingWord[0] & CAPS_MASK) != 0 ? CAPS_MASK : 0)
                l = 1
            }
            if quickEnd && idx - 2 >= 0 && !isConsonant(chr(idx - 2)),
               let qec = vnQuickEndConsonant[chr(idx - 1)] {
                hCode = HookCodeState.restore.rawValue
                if l == 1 { hNCC += 1 } else { hBPC = 1; hNCC = 2 }
                if idx < ENGINE_MAX_BUFF - 1 { idx += 1 }
                typingWord[idx - 1] = UInt32(qec[1]) | ((typingWord[idx - 2] & CAPS_MASK) != 0 ? CAPS_MASK : 0)
                typingWord[idx - 2] = UInt32(qec[0]) | ((typingWord[idx - 2] & CAPS_MASK) != 0 ? CAPS_MASK : 0)
                l = 1
            }
            if l == 1 {
                hasHandleQuickConsonant = true
                for i in stride(from: idx - 1, through: 0, by: -1) { hData[idx - 1 - i] = get(typingWord[i]) }
                return true
            }
        }
        return false
    }

    func vTempOffSpellChecking() {
        if useSpellCheckingBefore { setSpellCheckingEnabled(!isSpellCheckingEnabled()) }
    }

    func vSetCheckSpelling() { useSpellCheckingBefore = isSpellCheckingEnabled() }
    func vTempOffEngine(_ off: Bool) { willTempOffEngine = off }
    func vRestoreToRawKeys() -> Bool { restoreToRawKeys() }

    // MARK: - Restore session (EngineRestoreSession.inc)

    func getEngineCharFromUnicode(_ ch: UInt16) -> UInt32 {
        refreshRuntimeLayoutSnapshot()
        let ct = Int(runtimeCodeTableSnapshot)
        guard ct < vnCodeTable.count else { return UInt32(ch) | PURE_CHARACTER_MASK }
        let table = vnCodeTable[ct]
        for (key, vals) in table {
            for (i, v) in vals.enumerated() where v == ch {
                var engineChar = key & CHAR_MASK
                let isCaps = (i % 2 == 0)
                if isCaps { engineChar |= CAPS_MASK }
                if (key & TONE_MASK) != 0 { engineChar |= TONE_MASK }
                if (key & TONEW_MASK) != 0 { engineChar |= TONEW_MASK }
                if (key & (TONE_MASK | TONEW_MASK)) == 0 {
                    if i <= 1 { engineChar |= TONE_MASK }
                    else if i <= 3 { engineChar |= TONEW_MASK }
                    else if i <= 5 { engineChar |= MARK1_MASK }
                    else if i <= 7 { engineChar |= MARK2_MASK }
                    else if i <= 9 { engineChar |= MARK3_MASK }
                    else if i <= 11 { engineChar |= MARK4_MASK }
                    else if i <= 13 { engineChar |= MARK5_MASK }
                } else {
                    if i <= 1 { engineChar |= MARK1_MASK }
                    else if i <= 3 { engineChar |= MARK2_MASK }
                    else if i <= 5 { engineChar |= MARK3_MASK }
                    else if i <= 7 { engineChar |= MARK4_MASK }
                    else if i <= 9 { engineChar |= MARK5_MASK }
                }
                engineChar |= CHAR_CODE_MASK
                return engineChar
            }
        }
        if ch < 128, let mapped = vnCharacterMap[UInt32(ch)] { return mapped }
        return UInt32(ch) | PURE_CHARACTER_MASK
    }

    func vRestoreSessionWithWord(_ word: [UInt16]) {
        let pendingKeys = Array(keyStates.prefix(stateIdx))
        startNewSession()
        for (_, ch) in word.prefix(ENGINE_MAX_BUFF).enumerated() {
            let engineChar = getEngineCharFromUnicode(ch)
            typingWord[idx] = engineChar
            keyStates[stateIdx] = engineChar
            idx += 1; stateIdx += 1
        }
        saveWord()
        checkSpelling()
        for keyData in pendingKeys {
            let keyCode = UInt16(keyData & CHAR_MASK)
            let wasCaps = (keyData & CAPS_MASK) != 0
            vKeyHandleEvent(
                event: VKeyEvent.keyboard,
                state: VKeyEventState.keyDown,
                data: keyCode,
                capsStatus: wasCaps ? 1 : 0,
                otherControlKey: false
            )
        }
    }

    // MARK: - Session bootstrap (EngineSessionBootstrap.inc)

    func vPrimeUpperCaseFirstChar() {
        if phtvRuntimeUpperCaseFirstCharEnabled() != 0 && phtvRuntimeUpperCaseExcludedForVietnamese() == 0 {
            upperCaseStatus = 2
            upperCaseEllipsisContinuation = false
        }
    }

    func vKeyInit() {
        refreshRuntimeLayoutSnapshot()
        idx = 0; stateIdx = 0
        stopShowingWordAsTyped()
        hasQuickTelexExpansionInSession = false
        useSpellCheckingBefore = isSpellCheckingEnabled()
        typingStatesData.removeAll(); typingStates.removeAll(); longWordHelper.removeAll()
        vPrimeUpperCaseFirstChar()
    }

    // MARK: - Word break helpers (EngineWordBreakHelpers.inc)

    func isWordBreak(event: VKeyEvent, state: VKeyEventState, data: UInt16) -> Bool {
        if event == .mouse { return true }
        return kBreakCode.contains(data)
    }

    func isMacroBreakCode(_ data: UInt16) -> Bool { kMacroBreakCode.contains(data) }

    func isBracketPunctuationBreak(_ data: UInt16) -> Bool {
        data == KEY_LEFT_BRACKET || data == KEY_RIGHT_BRACKET
    }

    func isShiftedNumericPunctuationBreak(_ data: UInt16, _ capsStatus: UInt8) -> Bool {
        guard capsStatus == 1 else { return false }
        return isNumberKey(data)
    }

    func isAutoRestoreWordBreak(event: VKeyEvent, state: VKeyEventState, data: UInt16, capsStatus: UInt8) -> Bool {
        isWordBreak(event: event, state: state, data: data) ||
        isShiftedNumericPunctuationBreak(data, capsStatus)
    }

    func isLikelyUppercaseAbbreviation(_ keyStatesPtr: [UInt32], _ count: Int) -> Bool {
        guard count > 0 && count <= 12 else { return false }
        var allDigits = true
        for i in 0..<count where !isNumberKey(UInt16(keyStatesPtr[i] & 0x3F)) { allDigits = false; break }
        if allDigits { return true }
        if count == 1 { return true }
        if count <= 5 {
            let word = detectorKeyStatesToString(keyStatesPtr, count)
            if word.count == count && kAbbreviations.contains(word) { return true }
        }
        return false
    }

    func isSentenceTerminator(_ data: UInt16, _ capsStatus: UInt8) -> Bool {
        if data == KEY_ENTER || data == KEY_RETURN { return true }
        if data == KEY_DOT && capsStatus != 1 {
            if isLikelyUppercaseAbbreviation(Array(keyStates.prefix(stateIdx)), stateIdx) { return false }
            return true
        }
        if capsStatus == 1 && (data == KEY_SLASH || data == KEY_1) { return true }
        return false
    }

    func isUppercaseSkippablePunctuation(_ data: UInt16, _ capsStatus: UInt8) -> Bool {
        if data == KEY_QUOTE { return true }
        if data == KEY_LEFT_BRACKET || data == KEY_RIGHT_BRACKET { return true }
        if capsStatus == 1 && (data == KEY_9 || data == KEY_0) { return true }
        return false
    }

    func isEnglishLetterKeyCode(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case KEY_A, KEY_B, KEY_C, KEY_D, KEY_E, KEY_F, KEY_G, KEY_H, KEY_I, KEY_J,
             KEY_K, KEY_L, KEY_M, KEY_N, KEY_O, KEY_P, KEY_Q, KEY_R, KEY_S, KEY_T,
             KEY_U, KEY_V, KEY_W, KEY_X, KEY_Y, KEY_Z: return true
        default: return false
        }
    }

    func isDigitKeyCode(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9: return true
        default: return false
        }
    }

    func getEnglishLookupStateLength() -> Int {
        var lookupLen = stateIdx
        while lookupLen > 0 {
            let kc = UInt16(keyStates[lookupLen - 1] & UInt32(CHAR_MASK))
            if isEnglishLetterKeyCode(kc) { break }
            lookupLen -= 1
        }
        return lookupLen
    }

    func hasOnlyTrailingDigitKeyStates(_ startIndex: Int) -> Bool {
        guard startIndex >= 0 && startIndex < stateIdx else { return false }
        for idx2 in startIndex..<stateIdx {
            if !isDigitKeyCode(UInt16(keyStates[idx2] & UInt32(CHAR_MASK))) { return false }
        }
        return true
    }

    func hasOnlyEnglishLetterKeyStates(_ length: Int) -> Bool {
        guard length > 0 else { return false }
        for idx2 in 0..<length {
            if !isEnglishLetterKeyCode(UInt16(keyStates[idx2] & UInt32(CHAR_MASK))) { return false }
        }
        return true
    }

    func hasVietnameseTransformsInTypingWord(_ length: Int) -> Bool {
        guard length > 0 else { return false }
        for idx2 in 0..<min(length, ENGINE_MAX_BUFF) {
            if (typingWord[idx2] & (MARK_MASK | TONE_MASK | TONEW_MASK | STANDALONE_MASK)) != 0 { return true }
        }
        return false
    }

    func hasVietnameseToneMarksInTypingWord(_ length: Int) -> Bool {
        guard length > 0 else { return false }
        for idx2 in 0..<min(length, ENGINE_MAX_BUFF) {
            if (typingWord[idx2] & MARK_MASK) != 0 { return true }
        }
        return false
    }

    func isVowelKeyCode(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case KEY_A, KEY_E, KEY_I, KEY_O, KEY_U, KEY_Y: return true
        default: return false
        }
    }

    func hasAdjacentRepeatedVowelKeyStates(_ keySlice: [UInt32], _ length: Int) -> Bool {
        guard length >= 2 else { return false }
        var previousKey = UInt16(keySlice[0] & UInt32(CHAR_MASK))
        for idx2 in 1..<length {
            let currentKey = UInt16(keySlice[idx2] & UInt32(CHAR_MASK))
            if currentKey == previousKey && isVowelKeyCode(currentKey) {
                return true
            }
            previousKey = currentKey
        }
        return false
    }

    func isSimpleTelexEnglishDoubleVowelWord(_ keySlice: [UInt32], _ length: Int) -> Bool {
        guard runtimeInputTypeSnapshot == 2 || runtimeInputTypeSnapshot == 3 else { return false }
        guard length > 2,
              isMarkKey(UInt16(keySlice[length - 1] & UInt32(CHAR_MASK))),
              hasAdjacentRepeatedVowelKeyStates(keySlice, length) else {
            return false
        }
        if shouldPreferVietnameseForSimpleTelexDoubleVowelConflict(keySlice, length) {
            return false
        }
        return detectorIsEnglishWord(keySlice, length)
    }

    func repeatedVowelBeforeTrailingTone(_ keySlice: [UInt32], _ length: Int) -> UInt16? {
        guard length >= 3,
              isMarkKey(UInt16(keySlice[length - 1] & UInt32(CHAR_MASK))) else {
            return nil
        }
        for idx2 in 1..<(length - 1) {
            let previousKey = UInt16(keySlice[idx2 - 1] & UInt32(CHAR_MASK))
            let currentKey = UInt16(keySlice[idx2] & UInt32(CHAR_MASK))
            if currentKey == previousKey && isVowelKeyCode(currentKey) {
                return currentKey
            }
        }
        return nil
    }

    func hasGHEFamilyInitial(_ keySlice: [UInt32], _ length: Int) -> Bool {
        guard length >= 4 else { return false }
        let first = UInt16(keySlice[0] & UInt32(CHAR_MASK))
        let second = UInt16(keySlice[1] & UInt32(CHAR_MASK))
        if first == KEY_G && second == KEY_H { return true }
        guard length >= 5 else { return false }
        let third = UInt16(keySlice[2] & UInt32(CHAR_MASK))
        return first == KEY_N && second == KEY_G && third == KEY_H
    }

    func transformedTypingWordHasVietnameseCanonicalTelexMatch() -> Bool {
        guard idx > 0, hasVietnameseTransformsInTypingWord(idx) else { return false }
        return isVietnameseWordFromTypingWord(idx) || isVietnameseFromCanonicalTelex(idx)
    }

    func shouldPreferVietnameseForSimpleTelexDoubleVowelConflict(_ keySlice: [UInt32], _ length: Int) -> Bool {
        guard let repeatedVowel = repeatedVowelBeforeTrailingTone(keySlice, length) else {
            return false
        }

        // Match Telex precedence: a valid Vietnamese reading wins before
        // Simple Telex restores a double-vowel sequence as dictionary English.
        if detectorIsVietnameseWord(keySlice, length) {
            return true
        }

        if repeatedVowel == KEY_E && hasGHEFamilyInitial(keySlice, length) {
            return true
        }

        if repeatedVowel == KEY_A && length <= 4 {
            return true
        }

        if repeatedVowel == KEY_O && transformedTypingWordHasVietnameseCanonicalTelexMatch() {
            return true
        }

        return false
    }

    func shouldRestoreSimpleTelexEnglishDoubleVowelRawKeys() -> Bool {
        guard phtvRuntimeAutoRestoreEnglishWordEnabled() != 0,
              autoRestoreEnglishModeValue() == Int32(AutoRestoreEnglishMode.englishOnly.rawValue),
              stateIdx > 2,
              hasVietnameseTransformsInTypingWord(idx) else {
            return false
        }

        let keySlice = Array(keyStates.prefix(stateIdx))
        if isSimpleTelexEnglishDoubleVowelWord(keySlice, stateIdx) {
            return true
        }

        if stateIdx > 3 {
            let priorLength = stateIdx - 1
            let priorSlice = Array(keyStates.prefix(priorLength))
            if isSimpleTelexEnglishDoubleVowelWord(priorSlice, priorLength) {
                return true
            }
        }

        return false
    }

    // MARK: - Telex leading-WW escape (e.g., "wwork" → "work")
    //
    // In Telex, `w` is mapped to `ư`, so users frequently double the W key
    // as the canonical Telex cancel signal when they actually want a literal
    // English word starting with W (e.g. "Work"). The first W shapes the
    // buffer into Vietnamese ("Ư"); the second cancels back to "W"; but
    // every following letter still goes through Telex tone transforms, so
    // the buffer ends up as e.g. "Wỏk" instead of "Work".
    //
    // This mirrors `isSimpleTelexEnglishDoubleVowelWord` (#175 — vowel pairs
    // like "ee" in "career") but for a leading repeated CONSONANT key that
    // doubles as a Telex tone macro. Gated by the same auto-restore-English
    // toggle so that users who deliberately disable English restoration
    // (typical Vietnamese-only typists) still see the literal Vi composition.

    func isTelexLeadingDoubleConsonantEnglishWord(_ keySlice: [UInt32], _ length: Int) -> Bool {
        guard runtimeInputTypeSnapshot == 0 || runtimeInputTypeSnapshot == 2 || runtimeInputTypeSnapshot == 3 else { return false }
        guard length >= 3 else { return false }

        let first = UInt16(keySlice[0] & UInt32(CHAR_MASK))
        let second = UInt16(keySlice[1] & UInt32(CHAR_MASK))
        guard first == second, first == KEY_W else { return false }

        let dedupedSlice = Array(keySlice.dropFirst().prefix(length - 1))
        return detectorIsEnglishWord(dedupedSlice, length - 1)
    }

    func shouldRestoreTelexLeadingDoubleConsonantRawKeys() -> Bool {
        guard phtvRuntimeAutoRestoreEnglishWordEnabled() != 0,
              autoRestoreEnglishModeValue() == Int32(AutoRestoreEnglishMode.englishOnly.rawValue),
              stateIdx > 2,
              hasVietnameseTransformsInTypingWord(idx) else {
            return false
        }

        let keySlice = Array(keyStates.prefix(stateIdx))
        if isTelexLeadingDoubleConsonantEnglishWord(keySlice, stateIdx) {
            return true
        }

        if stateIdx > 3 {
            let priorLength = stateIdx - 1
            let priorSlice = Array(keyStates.prefix(priorLength))
            if isTelexLeadingDoubleConsonantEnglishWord(priorSlice, priorLength) {
                return true
            }
        }

        return false
    }

    // MARK: - Telex internal adjacent-duplicate escape (e.g., "carreer" → "career")
    //
    // Mid-word tone-marker keys inadvertently apply Vietnamese tones to the
    // preceding vowel (`career` typed as 6 keys becomes `carể` because
    // `r` is the hỏi marker). Users who deliberately want the English form
    // type the offending key twice — `carreer`, `harrd`, `worrd` — relying
    // on the Telex cancel rule to neutralise the tone, then expect the
    // engine to recognise the de-duplicated form as English and restore.
    //
    // Gated by the same auto-restore-English toggle as #175 / WW so users
    // who type Vi-only see the literal Vi composition. The leading-dup
    // case is handled separately by `restoreToRawKeysSkippingFirstDuplicate`
    // (single-W escape); skip position 0 here so legitimate Telex compose
    // macros (`dd → đ`, `aa → â`, …) are never mis-restored.

    func detectEnglishViaSingleAdjacentDedup(_ keySlice: [UInt32], _ length: Int) -> [UInt32]? {
        guard length >= 4 else { return nil }

        for i in 1..<(length - 1) {
            let cur = keySlice[i] & UInt32(CHAR_MASK)
            let next = keySlice[i + 1] & UInt32(CHAR_MASK)
            guard cur == next else { continue }

            var trial = Array(keySlice.prefix(length))
            trial.remove(at: i)
            if detectorIsEnglishWord(trial, length - 1) {
                return trial
            }
        }
        return nil
    }

    func shouldRestoreTelexAdjacentDedupRawKeys() -> [UInt32]? {
        guard phtvRuntimeAutoRestoreEnglishWordEnabled() != 0,
              autoRestoreEnglishModeValue() == Int32(AutoRestoreEnglishMode.englishOnly.rawValue),
              runtimeInputTypeSnapshot == 0 || runtimeInputTypeSnapshot == 2 || runtimeInputTypeSnapshot == 3,
              stateIdx >= 4,
              hasVietnameseTransformsInTypingWord(idx) else {
            return nil
        }

        let keySlice = Array(keyStates.prefix(stateIdx))
        // Skip when the full sequence is already an English word: maintainer's
        // #175 hook (or normal auto-restore on space) handles those, and
        // de-duplicating a 4-key English word like "beef" into "bef" would
        // be wrong.
        guard !detectorIsEnglishWord(keySlice, stateIdx) else { return nil }

        return detectEnglishViaSingleAdjacentDedup(keySlice, stateIdx)
    }

    func restoreToCustomKeySlice(_ trial: [UInt32]) -> Bool {
        guard !trial.isEmpty && idx > 0 else { return false }

        var hasTransforms = false
        for ii in 0..<idx where (typingWord[ii] & (MARK_MASK | TONE_MASK | TONEW_MASK | STANDALONE_MASK)) != 0 {
            hasTransforms = true; break
        }
        guard hasTransforms else { return false }

        let leadingCaps = (typingWord[0] & CAPS_MASK) != 0
            || (keyStates[0] & CAPS_MASK) != 0

        let outputCount = trial.count
        hCode = HookCodeState.restore.rawValue
        hBPC = idx
        hNCC = outputCount

        for i in 0..<outputCount {
            var rawKey = trial[i]
            if i == 0 && leadingCaps {
                rawKey |= CAPS_MASK
            }
            typingWord[i] = rawKey
            hData[outputCount - 1 - i] = rawKey
        }
        idx = outputCount
        return true
    }

    func restoreToRawKeysSkippingFirstDuplicate() -> Bool {
        guard stateIdx > 1 && idx > 0 else { return false }

        let first = UInt16(keyStates[0] & UInt32(CHAR_MASK))
        let second = UInt16(keyStates[1] & UInt32(CHAR_MASK))
        guard first == second else { return false }

        var hasTransforms = false
        for ii in 0..<idx where (typingWord[ii] & (MARK_MASK | TONE_MASK | TONEW_MASK | STANDALONE_MASK)) != 0 {
            hasTransforms = true; break
        }
        guard hasTransforms else { return false }

        // Carry caps from the (possibly transformed) typingWord first char or
        // the original keystroke so that user-supplied Shift on the leading
        // surviving key (e.g. WW + Ar = "War") survives the de-duplicating
        // restore.
        let leadingCapsFromTransform = (typingWord[0] & CAPS_MASK) != 0
            || (keyStates[0] & CAPS_MASK) != 0

        let outputCount = stateIdx - 1
        hCode = HookCodeState.restore.rawValue
        hBPC = idx
        hNCC = outputCount

        for i in 0..<outputCount {
            var rawKey = keyStates[i + 1]
            if i == 0 && leadingCapsFromTransform {
                rawKey |= CAPS_MASK
            }
            typingWord[i] = rawKey
            hData[outputCount - 1 - i] = rawKey
        }
        idx = outputCount
        return true
    }

    func isPureEnglishWordFromTypingWord(_ length: Int) -> Bool {
        guard length > 0 else { return false }
        guard !hasVietnameseTransformsInTypingWord(length) else { return false }
        let typingSlice = Array(typingWord.prefix(length))
        return detectorIsEnglishWord(typingSlice, length)
    }

    /// Preserve deliberate all-capital consonant abbreviations containing Đ.
    /// Vowel-bearing English words still follow the normal restore policy.
    func isUppercaseDAbbreviation() -> Bool {
        guard idx > 0 else { return false }
        var hasD = false
        for i in 0..<idx {
            let value = typingWord[i]
            guard (value & CAPS_MASK) != 0, isConsonant(chr(i)),
                  isEnglishLetterKeyCode(chr(i)), (value & (MARK_MASK | TONEW_MASK)) == 0 else { return false }
            if (value & TONE_MASK) != 0 {
                guard chr(i) == KEY_D else { return false }
                hasD = true
            }
        }
        return hasD
    }

    /// The keys spell an English word, and what Telex made of them says that
    /// English was meant:
    /// - no Vietnamese syllable is written like that: "market" is "mảket",
    ///   "data" is "dât", "text" is "tẽt";
    /// - it is a syllable no word uses, while the English one is common: "door";
    /// - some keys left no trace: "cars" is "cá", "sorry" is "sory".
    func prefersEnglishReading(_ keys: [UInt32], letterCount: Int, englishOnly: Bool) -> Bool {
        // VNI marks are digits, so its letters always stay as typed.
        guard runtimeInputTypeSnapshot != 1,
              letterCount > 1, letterCount <= typingWord.count else { return false }
        let word = Array(typingWord.prefix(letterCount))
        guard word != keys,
              detectorIsEnglishWord(keys, keys.count),
              !detectorIsCustomVietnameseWord(keys) else { return false }
        let commonness = detectorEnglishCommonness(keys)

        guard hasVietnameseTransformsInTypingWord(letterCount) else {
            let shownCommonness = detectorEnglishCommonness(word)
            if commonness != shownCommonness { return commonness > shownCommonness }
            // Typing a key twice is how its effect is undone: "off" for "of".
            return commonness > 0 && !undoesOneKey(keys, word)
        }

        switch vietnameseSpelling(of: word, customOnsets: !englishOnly) {
        case .impossible: return true
        case .lacksTone where commonness > 0: return true
        default: break
        }
        guard englishOnly, commonness > 0 else { return false }
        return !isVietnameseFromCanonicalTelex(letterCount)
            || hasUnusedKey(keys, word)
            // "was": a "w" of its own is more often an English one than "ư".
            || (commonness > 1 && (word[0] & STANDALONE_MASK) != 0)
    }

    private func undoesOneKey(_ keys: [UInt32], _ word: [UInt32]) -> Bool {
        guard keys.count == word.count + 1 else { return false }
        return (1..<keys.count).contains { index in
            guard chrOf(keys[index]) == chrOf(keys[index - 1]) else { return false }
            var once = keys
            once.remove(at: index)
            return once.map(chrOf) == word.map(chrOf)
        }
    }

    /// Whether a key left nothing in the word: a tone that another one
    /// replaced, or a hook that went away again.
    private func hasUnusedKey(_ keys: [UInt32], _ word: [UInt32]) -> Bool {
        let hookKeys = keys.count { chrOf($0) == KEY_W } - word.count { chrOf($0) == KEY_W }
        var used = min(hookKeys, word.count { ($0 & TONEW_MASK) != 0 })
        for value in word {
            if (value & STANDALONE_MASK) == 0 || chrOf(value) != KEY_U { used += 1 }
            if (value & TONE_MASK) != 0 { used += 1 }
            if (value & MARK_MASK) != 0 { used += 1 }
        }
        return keys.count > used
    }

    private enum VietnameseSpelling {
        case possible
        /// Right but for the tone its ending asks for: "dât", "môt".
        case lacksTone
        case impossible
    }

    private func vietnameseSpelling(of word: [UInt32], customOnsets: Bool) -> VietnameseSpelling {
        let (letters, tone) = spelled(word), extraOnsets = customOnsets ? self.customOnsets : []
        if PHTVVietnameseSyllable.isPossible(letters, tone: tone, extraOnsets: extraOnsets) { return .possible }
        if tone == .level, PHTVVietnameseSyllable.isPossible(letters, tone: .acute, extraOnsets: extraOnsets) { return .lacksTone }
        // Names such as "Đắk Lắk" are in the dictionary although no rule allows them.
        return isVietnameseFromCanonicalTelex(word.count) ? .possible : .impossible
    }

    /// The word in lower case without its tone, and the tone.
    private func spelled(_ word: [UInt32]) -> (letters: String, tone: PHTVVietnameseSyllable.Tone) {
        var letters = "", tone = PHTVVietnameseSyllable.Tone.level
        for value in word {
            let hat = (value & TONE_MASK) != 0, hook = (value & TONEW_MASK) != 0
            switch chrOf(value) {
            case KEY_A: letters += hat ? "â" : hook ? "ă" : "a"
            case KEY_E: letters += hat ? "ê" : "e"
            case KEY_O: letters += hat ? "ô" : hook ? "ơ" : "o"
            case KEY_U: letters += hook ? "ư" : "u"
            case KEY_D: letters += hat ? "đ" : "d"
            case let key: letters += lowercaseText([key])
            }
            switch value & MARK_MASK {
            case MARK1_MASK: tone = .acute
            case MARK2_MASK: tone = .grave
            case MARK3_MASK: tone = .hook
            case MARK4_MASK: tone = .tilde
            case MARK5_MASK: tone = .dot
            default: break
            }
        }
        return (letters, tone)
    }

    /// The initial consonants the user added: "fải", "zô".
    private var customOnsets: Set<String> {
        var onsets = Set(phtvRuntimeCustomConsonantRows().map(lowercaseText))
        // A "w" typed first is an "ư", except in Simple Telex 1.
        if runtimeInputTypeSnapshot != 2 { onsets.remove("w") }
        return onsets
    }

    /// Whether more keys can still make the word Vietnamese.
    /// - Parameter spelledRight: false to look at the letters alone. "gề" and
    ///   "cảt" are only misspelled, but no word begins with "yếtr".
    private func canStillBeVietnamese(customOnsets allowsCustomOnsets: Bool, spelledRight: Bool = true) -> Bool {
        let (letters, tone) = spelled(Array(typingWord.prefix(idx)))
        let allowsQuickStart = phtvRuntimeQuickStartConsonantEnabled() != 0
        var extraOnsets = allowsCustomOnsets ? customOnsets : []
        // The "w" of "wên" stayed a "w".
        if allowsCustomOnsets, chr(0) == KEY_W, phtvRuntimeCustomConsonantRows().contains([KEY_W]) { extraOnsets.insert("w") }
        if allowsQuickStart { extraOnsets.formUnion(vnQuickStartConsonant.keys.map { lowercaseText([$0]) }) }

        var spellings = [letters]
        // A space will make "bag" "bang" and "wê" "quê".
        if phtvRuntimeQuickEndConsonantEnabled() != 0, let ending = vnQuickEndConsonant[chr(idx - 1)] {
            spellings.append(letters.dropLast() + lowercaseText(ending))
        }
        if allowsQuickStart, chr(0) == KEY_U, (typingWord[0] & STANDALONE_MASK) != 0 {
            spellings += spellings.map { "w" + $0.dropFirst() }
        }
        return spellings.contains {
            PHTVVietnameseSyllable.canBegin(with: $0, tone: tone, extraOnsets: extraOnsets, spelledRight: spelledRight)
        } || isVietnameseFromCanonicalTelex(idx)
    }

    /// Whether a space will write a quick consonant out.
    private var endsAsQuickConsonant: Bool {
        guard idx > 1, !tempDisableKey else { return false }
        return phtvRuntimeQuickStartConsonantEnabled() != 0 && vnQuickStartConsonant[chr(0)] != nil
            || phtvRuntimeQuickEndConsonantEnabled() != 0 && !isConsonant(chr(idx - 2)) && vnQuickEndConsonant[chr(idx - 1)] != nil
    }

    /// What to do with the word when a space or another break key ends it.
    func evaluateAutoRestoreEnglishDecision()
        -> (restoreStateIndex: Int, canAutoRestore: Bool, shouldRestore: Bool, customRestoreSlice: [UInt32]?) {
        let englishStateIndex = getEnglishLookupStateLength()
        let isNonVietnameseMode = autoRestoreEnglishModeValue() == Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue)
        let canRestoreAlphanumeric = isNonVietnameseMode && stateIdx > 1 && stateIdx <= keyStates.count &&
            keyStates.prefix(stateIdx).allSatisfy { value in
                let code = UInt16(value & UInt32(CHAR_MASK))
                return isEnglishLetterKeyCode(code) || isDigitKeyCode(code)
            }
        let isPureLetter = englishStateIndex == stateIdx && hasOnlyEnglishLetterKeyStates(stateIdx)
        let isWithNumSuffix = englishStateIndex > 0 && englishStateIndex < stateIdx &&
            hasOnlyEnglishLetterKeyStates(englishStateIndex) &&
            hasOnlyTrailingDigitKeyStates(englishStateIndex)
        let canAutoRestore = isPureLetter || isWithNumSuffix || canRestoreAlphanumeric
        let restoreStateIndex = (isWithNumSuffix || canRestoreAlphanumeric) ? stateIdx : englishStateIndex

        guard phtvRuntimeAutoRestoreEnglishWordEnabled() != 0,
              idx > 0,
              keyStatesAreComplete, longWordHelper.isEmpty,
              !isUppercaseDAbbreviation(),
              englishStateIndex > 1,
              canAutoRestore else {
            return (restoreStateIndex, canAutoRestore, false, nil)
        }

        let keySlice = Array(keyStates.prefix(englishStateIndex))
        var shouldRestoreEnglish = false

        if isPureLetter || isWithNumSuffix,
           prefersEnglishReading(
               keySlice,
               letterCount: idx - (stateIdx - englishStateIndex),
               englishOnly: !isNonVietnameseMode
           ) {
            return (restoreStateIndex, canAutoRestore, true, nil)
        }

        let hasVietnameseDictionaryMatch = hasVietnameseDictionaryMatchForAutoRestore(
            keySlice,
            englishLength: englishStateIndex,
            typingLength: idx
        )

        if isNonVietnameseMode {
            shouldRestoreEnglish = !hasVietnameseDictionaryMatch
            if shouldRestoreEnglish &&
                shouldRespectExtendedConsonantLayoutInNonVietnameseMode(
                    keySlice,
                    englishLength: englishStateIndex
                ) {
                shouldRestoreEnglish = false
            }
            if shouldRestoreEnglish && isPureEnglishWordFromTypingWord(idx) {
                shouldRestoreEnglish = false
            }
        } else {
            shouldRestoreEnglish = !hasVietnameseDictionaryMatch && detectorShouldRestoreEnglish(keySlice, englishStateIndex)
            if !shouldRestoreEnglish && !hasVietnameseDictionaryMatch {
                if detectorIsEnglishWord(keySlice, englishStateIndex) &&
                   !detectorIsVietnameseWord(keySlice, englishStateIndex) &&
                   !isVietnameseWordFromTypingWord(idx) {
                    shouldRestoreEnglish = true
                }
            }
            if shouldRestoreEnglish && idx == 1 {
                if (typingWord[0] & (MARK_MASK | TONE_MASK | TONEW_MASK | STANDALONE_MASK)) != 0 {
                    shouldRestoreEnglish = false
                }
            }
            if shouldRestoreEnglish && hasVietnameseDictionaryMatch {
                shouldRestoreEnglish = false
            }
            if shouldRestoreEnglish {
                var isPureEnglish = true
                for k2 in 0..<idx where (typingWord[k2] & (MARK_MASK | TONE_MASK | TONEW_MASK | STANDALONE_MASK)) != 0 {
                    isPureEnglish = false
                    break
                }
                if isPureEnglish && isPureEnglishWordFromTypingWord(idx) {
                    shouldRestoreEnglish = false
                }
            }
            if shouldRestoreEnglish && isWithNumSuffix && !hasVietnameseTransformsInTypingWord(idx) {
                shouldRestoreEnglish = false
            }
        }

        if shouldRestoreEnglish {
            return (restoreStateIndex, canAutoRestore, true, nil)
        }

        // PR 177: check for custom deduped/english words only if we haven't already decided to restore,
        // and only if the current sequence is NOT a valid Vietnamese word.
        if !hasVietnameseDictionaryMatch && !isVietnameseWordFromTypingWord(idx) {
            if let dedupedSlice = shouldRestoreTelexAdjacentDedupRawKeys() {
                return (dedupedSlice.count, true, true, dedupedSlice)
            }
            if shouldRestoreTelexLeadingDoubleConsonantRawKeys() {
                let leadingCaps = (typingWord[0] & CAPS_MASK) != 0 || (keyStates[0] & CAPS_MASK) != 0
                var deduped = Array(keyStates.dropFirst().prefix(englishStateIndex - 1))
                if leadingCaps && !deduped.isEmpty { deduped[0] |= CAPS_MASK }
                return (deduped.count, true, true, deduped)
            }
            if shouldRestoreSimpleTelexEnglishDoubleVowelRawKeys() {
                return (englishStateIndex, true, true, nil)
            }
        }

        return (restoreStateIndex, canAutoRestore, false, nil)
    }

    func applyAutoRestoreEnglishDecision(
        _ decision: (restoreStateIndex: Int, canAutoRestore: Bool, shouldRestore: Bool, customRestoreSlice: [UInt32]?),
        handleCode: Int32
    ) -> Bool {
        guard idx > 0,
              decision.restoreStateIndex > 1,
              decision.canAutoRestore,
              decision.shouldRestore else {
            return false
        }

        let restoreCount = decision.customRestoreSlice?.count ?? decision.restoreStateIndex
        guard restoreCount == decision.restoreStateIndex,
              restoreCount > 1,
              restoreCount <= ENGINE_MAX_BUFF,
              restoreCount <= stateIdx,
              idx <= restoreCount else {
            NSLog(
                "[AutoEnglish] Skipping unsafe restore: idx=%d restore=%d state=%d custom=%@",
                idx,
                restoreCount,
                stateIdx,
                decision.customRestoreSlice == nil ? "NO" : "YES"
            )
            return false
        }
        let rawKeys = decision.customRestoreSlice ?? Array(keyStates.prefix(restoreCount))
        // The word is on screen as typed: deleting and typing it again would
        // only flicker.
        guard rawKeys != Array(typingWord.prefix(idx)) else { return false }

        hCode = handleCode
        hBPC = idx
        hNCC = restoreCount
        hExt = 5
        for (i, rawKey) in rawKeys.enumerated() {
            typingWord[i] = rawKey
            hData[restoreCount - 1 - i] = rawKey
        }
        if snapshotUpperCaseFirstChar != 0 && phtvRuntimeUpperCaseExcludedForVietnamese() == 0 &&
           shouldUpperCaseEnglishRestore && restoreCount > 0 {
            typingWord[0] |= CAPS_MASK
            hData[restoreCount - 1] |= CAPS_MASK
        }
        shouldUpperCaseEnglishRestore = false
        return true
    }

    // MARK: - Words shown as typed

    /// The word being typed and the keys that made it.
    private struct TypedWord {
        let letters: [UInt32], length: Int
        let keys: [UInt32], keyCount: Int
        let takesNoMarks: Bool, tookToneKeyAsLetter: Bool, hasQuickTelexExpansion: Bool
    }

    private var typedWord: TypedWord {
        get {
            TypedWord(letters: typingWord, length: idx, keys: keyStates, keyCount: stateIdx, takesNoMarks: tempDisableKey,
                      tookToneKeyAsLetter: tookToneKeyAsLetter, hasQuickTelexExpansion: hasQuickTelexExpansionInSession)
        }
        set {
            typingWord = newValue.letters; idx = newValue.length
            keyStates = newValue.keys; stateIdx = newValue.keyCount
            tempDisableKey = newValue.takesNoMarks
            tookToneKeyAsLetter = newValue.tookToneKeyAsLetter
            hasQuickTelexExpansionInSession = newValue.hasQuickTelexExpansion
        }
    }

    /// An engine that only composes: these keys, after this word if there is one.
    private func composer(
        after word: TypedWord? = nil, typing keys: some Sequence<UInt32> = [], takesToneKeysAsLetters: Bool = true
    ) -> PHTVVietnameseEngine {
        let engine = PHTVVietnameseEngine()
        engine.showsForeignWordsAsTyped = false
        engine.takesToneKeysAsLetters = takesToneKeysAsLetters
        engine.startNewSession()
        if let word { engine.typedWord = word }
        keys.forEach(engine.type)
        return engine
    }

    private func type(_ key: UInt32) {
        // Caps Lock rather than Shift, which would turn a digit into a sign.
        vKeyHandleEvent(event: .keyboard, state: .keyDown, data: chrOf(key),
                        capsStatus: (key & CAPS_MASK) != 0 ? 2 : 0, otherControlKey: false)
    }

    private func stopShowingWordAsTyped() {
        autoEnglishSessionActive = false
        composedReading = nil
        wordBeforeForeignKey = nil
        beganInEnglish = false
    }

    /// Whether to show the keys instead of what Telex makes of them.
    /// "yếtr" can no longer become Vietnamese, and "yesterday" begins with
    /// "yester" (issue #249).
    private func showsKeysAsTyped(insteadOf reading: PHTVVietnameseEngine) -> Bool {
        let keys = Array(keyStates.prefix(stateIdx)), word = Array(reading.typingWord.prefix(reading.idx))
        let isMarked = reading.hasVietnameseTransformsInTypingWord(reading.idx)
        guard isMarked || word.map(chrOf) != keys.map(chrOf) else { return autoEnglishSessionActive }

        let isEnglish = detectorIsEnglishWord(keys, keys.count), beginsEnglish = detectorBeginsEnglishWord(keys)
        guard autoEnglishSessionActive || isEnglish || beginsEnglish,
              !detectorBeginsCustomVietnameseWord(keys),
              // "đt" and "đc" are short for Vietnamese words.
              word.contains(where: { isVowelKeyCode(chrOf($0)) }) else { return false }

        if !isMarked, !reading.hasQuickTelexExpansionInSession {
            // A key typed twice took its mark back: "off" is "of", until more
            // letters show that both were meant, as in "office".
            return beginsEnglish && (autoEnglishSessionActive || !detectorBeginsEnglishWord(word))
        }
        guard reading.canStillBeVietnamese(customOnsets: true) else {
            // After an English beginning, a name or a typing error stays too.
            return isEnglish || beginsEnglish || beganInEnglish && !reading.canStillBeVietnamese(customOnsets: true, spelledRight: false)
        }
        guard !reading.endsAsQuickConsonant else { return false }
        // "expres" could be "ếp", but the rest of "express" is still to come.
        if autoEnglishSessionActive, beginsEnglish, !isEnglish { return true }
        // "fỏ" is Vietnamese only for those who write "f" for "ph", and "cát"
        // was "cart" a key ago: show what a space would leave there.
        guard autoEnglishSessionActive || !reading.canStillBeVietnamese(customOnsets: false) else { return false }
        let decision = reading.evaluateAutoRestoreEnglishDecision()
        return decision.canAutoRestore && decision.shouldRestore && decision.customRestoreSlice == nil
    }

    /// Runs after every letter; `alignOutput` then sends what changes on screen.
    private func chooseReading(wordBeforeKey: TypedWord) {
        if autoEnglishSessionActive {
            guard let composedReading, keyStatesAreComplete, !showsKeysAsTyped(insteadOf: composedReading) else { return }
            typedWord = composedReading.typedWord
            stopShowingWordAsTyped()
        } else {
            guard showsForeignWordsAsTyped, phtvRuntimeAutoRestoreEnglishWordEnabled() != 0,
                  runtimeInputTypeSnapshot != 1, stateIdx > 1, canRestoreRawKeys,
                  showsKeysAsTyped(insteadOf: self) else { return }
            composedReading = composer(after: typedWord)
            wordBeforeForeignKey = wordBeforeKey
            // The first letter may have become a capital on its own.
            keyStates[0] |= typingWord[0] & CAPS_MASK
            typingWord.replaceSubrange(0..<stateIdx, with: keyStates.prefix(stateIdx))
            idx = stateIdx
            autoEnglishSessionActive = true
            beganInEnglish = detectorBeginsEnglishWord(Array(keyStates.prefix(stateIdx)))
            hasQuickTelexExpansionInSession = false
            tookToneKeyAsLetter = false
        }
        // The edit is no longer a single letter added at the end.
        if hExt == 4 { hExt = 3 }
    }

    /// Backspace in a word shown as typed takes back a key together with what
    /// it changed: without its "d", "card" is "cả" again.
    private func takeBackLastKey() -> Bool {
        guard autoEnglishSessionActive, let wordBeforeForeignKey, keyStatesAreComplete, longWordHelper.isEmpty,
              idx == stateIdx, stateIdx > wordBeforeForeignKey.keyCount else { return false }
        let shown = shownWord()
        let keys = keyStates[wordBeforeForeignKey.keyCount..<(stateIdx - 1)]
        if keys.isEmpty {
            typedWord = wordBeforeForeignKey
            stopShowingWordAsTyped()
        } else {
            idx -= 1; stateIdx -= 1
            composedReading = composer(after: wordBeforeForeignKey, typing: keys)
        }
        hBPC = 0; hNCC = 0
        alignOutput(withShown: shown, key: KEY_DELETE)
        return true
    }

    /// The word ends and is on screen as typed. That is what stays, unless the
    /// keys do make a word: "worrd" was typed to get "word", and "forw" is "fở"
    /// for those who write "f" for "ph".
    private func finishWordShownAsTyped(_ handleCode: Int32) {
        hCode = HookCodeState.doNothing.rawValue
        guard let composedReading, keyStatesAreComplete else { return }
        let isVietnameseText = composedReading.canStillBeVietnamese(customOnsets: true, spelledRight: false)
        var word = composedReading.wordAfterRestore()
        guard !word.isEmpty,
              isVietnameseText || !composedReading.hasVietnameseTransformsInTypingWord(word.count) else { return }
        word[0] |= typingWord[0] & CAPS_MASK
        replaceShownWord(with: word, handleCode)
    }

    /// What the settings for foreign words make of this one when it ends.
    private func wordAfterRestore() -> [UInt32] {
        if isSpellCheckingEnabled() { checkSpelling(forceCheckVowel: true) }
        let handleCode = HookCodeState.restore.rawValue
        if applyAutoRestoreEnglishDecision(evaluateAutoRestoreEnglishDecision(), handleCode: handleCode) {
            idx = hNCC
        } else if tempDisableKey, phtvRuntimeRestoreIfWrongSpellingEnabled() != 0 {
            _ = checkRestoreIfWrongSpelling(handleCode)
        }
        return Array(typingWord.prefix(idx))
    }

    /// Puts another word in the place of the one on screen. The key that ended
    /// the word follows it.
    private func replaceShownWord(with word: [UInt32], _ handleCode: Int32) {
        let shown = shownWord()
        typingWord.replaceSubrange(0..<word.count, with: word)
        idx = word.count
        let wanted = shownWord()
        guard shown != wanted else {
            hCode = HookCodeState.doNothing.rawValue
            return
        }
        let kept = zip(shown, wanted).prefix { $0 == $1 }.count
        hCode = handleCode; hExt = 5
        hBPC = shown.count - kept
        hNCC = wanted.count - kept
        for (i, code) in wanted[kept...].reversed().enumerated() { hData[i] = code }
    }

    /// "hues" is an English word, so its "s" was shown as a letter. The "e"
    /// of "huese" then says that Vietnamese was meant: compose the word after
    /// all. Returns false when the keys do not add up to a Vietnamese word.
    private func composeVietnameseAfterAll(_ data: UInt16) -> Bool {
        guard tookToneKeyAsLetter, isKeyDouble(data) || isKeyW(data) || isKeyD(data),
              keyStatesAreComplete, longWordHelper.isEmpty else { return false }
        let keys = Array(keyStates.prefix(stateIdx))
        guard !detectorIsEnglishWord(keys, keys.count), !detectorBeginsEnglishWord(keys) else { return false }

        let other = composer(typing: keys.dropLast(), takesToneKeysAsLetters: false)
        let lengthBefore = other.idx
        other.type(keys[keys.count - 1])
        // The last key must have shaped a letter, not added one.
        guard other.idx > 0, other.idx == lengthBefore,
              other.isVietnameseFromCanonicalTelex(other.idx) else { return false }

        typingWord = other.typingWord
        idx = other.idx
        tempDisableKey = other.tempDisableKey
        tookToneKeyAsLetter = false
        return true
    }

    /// "yeste" kept its letters because "yesterday" begins like that. The word
    /// ends there, so it was "yết".
    private func composeVietnameseAtLast(_ handleCode: Int32) -> Bool {
        guard tookToneKeyAsLetter, canRestoreRawKeys else { return false }
        let keys = Array(keyStates.prefix(stateIdx))
        guard !detectorIsEnglishWord(keys, keys.count) else { return false }
        let other = composer(typing: keys, takesToneKeysAsLetters: false)
        guard other.isVietnameseFromCanonicalTelex(other.idx) else { return false }
        replaceShownWord(with: Array(other.typingWord.prefix(other.idx)), handleCode)
        return true
    }

    func shouldBypassSpecialKeyForEnglishWordConflict(_ data: UInt16) -> Bool {
        guard takesToneKeysAsLetters else { return false }
        guard phtvRuntimeAutoRestoreEnglishWordEnabled() != 0 else { return false }
        guard autoRestoreEnglishModeValue() == Int32(AutoRestoreEnglishMode.englishOnly.rawValue) else {
            return false
        }
        let isTelexWConflict =
            (runtimeInputTypeSnapshot == 0 || runtimeInputTypeSnapshot == 2 || runtimeInputTypeSnapshot == 3) &&
            data == KEY_W
        guard isMarkKey(data) || isTelexWConflict else { return false }
        // Once Telex has already shaped the in-progress word (đ/ư/â or tone marks),
        // keep mark keys in the Vietnamese flow instead of treating them as raw ASCII.
        guard !hasVietnameseTransformsInTypingWord(idx) else { return false }

        let englishLength = getEnglishLookupStateLength()
        guard englishLength > 2, englishLength == stateIdx else { return false }

        let keySlice = Array(keyStates.prefix(englishLength))
        if isSimpleTelexEnglishDoubleVowelWord(keySlice, englishLength) {
            return true
        }
        if englishLength > 3 {
            let priorLength = englishLength - 1
            let priorSlice = Array(keyStates.prefix(priorLength))
            if isSimpleTelexEnglishDoubleVowelWord(priorSlice, priorLength) {
                return true
            }
        }

        guard detectorShouldRestoreEnglish(keySlice, englishLength) else { return false }
        guard detectorIsEnglishWord(keySlice, englishLength) else { return false }
        guard !detectorIsVietnameseWord(keySlice, englishLength) else { return false }

        return true
    }

    // MARK: - English mode (EngineEnglishMode.inc)

    func vEnglishMode(state: VKeyEventState, data: UInt16, isCaps: Bool, otherControlKey: Bool) {
        refreshRuntimeLayoutSnapshot()
        hCode = HookCodeState.doNothing.rawValue
        guard phtvRuntimeUseMacroEnabled() != 0 else {
            hMacroKey.removeAll(); hMacroRawKey.removeAll(); hasHandledMacro = false
            return
        }
        if state == .mouseDown || otherControlKey {
            hMacroKey.removeAll(); hMacroRawKey.removeAll(); hasHandledMacro = false; willTempOffEngine = false
        } else if data == KEY_SPACE || isMacroBreakCode(data) {
            if !hasHandledMacro && (findMacro(&hMacroKey, &hMacroData) || (!hMacroRawKey.isEmpty && hMacroRawKey != hMacroKey && findMacro(&hMacroRawKey, &hMacroData))) {
                hCode = HookCodeState.replaceMacro.rawValue
                hBPC = hMacroKey.count
            }
            hMacroKey.removeAll(); hMacroRawKey.removeAll(); hasHandledMacro = false; willTempOffEngine = false
        } else if data == KEY_DELETE {
            if !hMacroKey.isEmpty { hMacroKey.removeLast() } else { willTempOffEngine = false }
            if !hMacroRawKey.isEmpty { hMacroRawKey.removeLast() }
        } else {
            if isWordBreak(event: .keyboard, state: state, data: data) && !kCharKeyCode.contains(data) {
                hMacroKey.removeAll(); hMacroRawKey.removeAll(); hasHandledMacro = false; willTempOffEngine = false
            } else {
                if !willTempOffEngine {
                    hMacroKey.append(UInt32(data) | (isCaps ? CAPS_MASK : 0))
                    hMacroRawKey.append(UInt32(data) | (isCaps ? CAPS_MASK : 0))
                }
            }
        }
    }

    // MARK: - Main key handle event (EngineKeyHandleEvent.inc)

    func vKeyHandleEvent(event: VKeyEvent, state: VKeyEventState, data: UInt16, capsStatus: UInt8, otherControlKey: Bool) {
        refreshRuntimeLayoutSnapshot()
        if phtvRuntimeRestoreOnEscapeEnabled() != 0 && idx > 0 && data == KEY_ESC {
            if restoreToRawKeys() { return }
        }

        isCaps = (capsStatus == 1 || capsStatus == 2)
        let isAutoRestoreBreakKey = isAutoRestoreWordBreak(event: event, state: state, data: data, capsStatus: capsStatus)
        // Brackets trigger auto-restore only when there are more than 2 trailing English
        // letters in keyStates. getEnglishLookupStateLength() stops counting at any non-letter
        // key (including a previous bracket), so:
        //   - ph] → phư:  getEnglishLookupStateLength=2, not >2 → handleMainFlow ✓
        //   - phư[→ phươ: last keyState is KEY_RIGHT_BRACKET (not a letter) → returns 2, not >2 → handleMainFlow ✓
        //   - ][ → ươ:    last keyState is KEY_RIGHT_BRACKET → returns 0, not >2 → handleMainFlow ✓
        //   - terminal[ → auto-restore: returns 8 >2 → handleWordBreak ✓
        let isBracketAutoRestore = isBracketPunctuationBreak(data) && (getEnglishLookupStateLength() > 2 || autoEnglishSessionActive)

        if (isNumberKey(data) && capsStatus == 1) || otherControlKey || isAutoRestoreBreakKey || isBracketAutoRestore || (idx == 0 && isNumberKey(data)) {
            handleWordBreak(event: event, state: state, data: data, capsStatus: capsStatus, otherControlKey: otherControlKey, isAutoRestoreBreakKey: isAutoRestoreBreakKey || isBracketAutoRestore)
        } else if data == KEY_SPACE {
            handleSpace(state: state, data: data)
        } else if data == KEY_DELETE {
            handleDelete()
        } else {
            handleMainFlow(state: state, data: data, otherControlKey: otherControlKey)
        }
    }

    // MARK: - Word break handler

    func handleWordBreak(event: VKeyEvent, state: VKeyEventState, data: UInt16, capsStatus: UInt8, otherControlKey: Bool, isAutoRestoreBreakKey: Bool) {
        hCode = HookCodeState.doNothing.rawValue
        hBPC = 0; hNCC = 0; hExt = 1

        if phtvRuntimeUseMacroEnabled() != 0 && isMacroBreakCode(data) && !hasHandledMacro &&
            (findMacro(&hMacroKey, &hMacroData) || (!hMacroRawKey.isEmpty && hMacroRawKey != hMacroKey && findMacro(&hMacroRawKey, &hMacroData))) {
            hCode = HookCodeState.replaceMacro.rawValue
            hBPC = hMacroKey.count
            hasHandledMacro = true
        } else if autoEnglishSessionActive {
            // Esc asks for the keys as typed, and there they are.
            if isAutoRestoreBreakKey, data != KEY_ESC { finishWordShownAsTyped(HookCodeState.restoreAndStartNewSession.rawValue) }
        } else if (phtvRuntimeQuickStartConsonantEnabled() != 0 || phtvRuntimeQuickEndConsonantEnabled() != 0) &&
                    !tempDisableKey && isMacroBreakCode(data) && checkQuickConsonant() {
            // Quick consonant expansions take priority over auto-restore so shorthand
            // typing is not converted back to raw English first.
        } else if isAutoRestoreBreakKey, data != KEY_ESC, composeVietnameseAtLast(HookCodeState.restoreAndStartNewSession.rawValue) {
            // What the word became is on its way to the app.
        } else if phtvRuntimeAutoRestoreEnglishWordEnabled() != 0 && isAutoRestoreBreakKey {
            if isSpellCheckingEnabled() { checkSpelling(forceCheckVowel: true) }
            let decision = evaluateAutoRestoreEnglishDecision()
            if applyAutoRestoreEnglishDecision(
                decision,
                handleCode: HookCodeState.restoreAndStartNewSession.rawValue
            ) {
                idx = hNCC
            } else if tempDisableKey && phtvRuntimeRestoreIfWrongSpellingEnabled() != 0 {
                _ = checkRestoreIfWrongSpelling(HookCodeState.restoreAndStartNewSession.rawValue)
            }
        } else if isAutoRestoreBreakKey {
            if !tempDisableKey && isSpellCheckingEnabled() { checkSpelling(forceCheckVowel: true) }
            if tempDisableKey {
                hCode = HookCodeState.doNothing.rawValue
            }
        }

        // EngineKeyHandleEventWordBreakPost.inc
        isCharKeyCode = state == .keyDown && kCharKeyCode.contains(data)
        if !isCharKeyCode {
            specialChar.removeAll(); typingStates.removeAll()
        } else {
            if spaceCount > 0 { saveWord(UInt32(KEY_SPACE), spaceCount); spaceCount = 0 } else { saveWord() }
            specialChar.append(UInt32(data) | (isCaps ? CAPS_MASK : 0))
            hExt = 3
        }

        let previousUpperCaseStatus = upperCaseStatus
        let previousUpperCaseNeedsSpaceConfirm = upperCaseNeedsSpaceConfirm
        let previousUpperCaseEllipsisContinuation = upperCaseEllipsisContinuation

        if hCode == HookCodeState.doNothing.rawValue { startNewSession() } else { closeWord() }
        setSpellCheckingEnabled(useSpellCheckingBefore)
        willTempOffEngine = false

        if phtvRuntimeUseMacroEnabled() != 0 {
            if !isCharKeyCode {
                hMacroKey.removeAll(); hMacroRawKey.removeAll()
            } else if hCode == HookCodeState.doNothing.rawValue {
                hMacroKey.append(UInt32(data) | (isCaps ? CAPS_MASK : 0))
                hMacroRawKey.append(UInt32(data) | (isCaps ? CAPS_MASK : 0))
            } else {
                rebuildMacroKeys()
            }
        }

        if snapshotUpperCaseFirstChar != 0 && phtvRuntimeUpperCaseExcludedForVietnamese() == 0 {
            if previousUpperCaseStatus == 2 && previousUpperCaseNeedsSpaceConfirm && data == KEY_DOT && capsStatus != 1 {
                upperCaseStatus = 0
                upperCaseNeedsSpaceConfirm = false
                upperCaseEllipsisContinuation = true
            } else if previousUpperCaseEllipsisContinuation && (data == KEY_DOT || data == KEY_SPACE) {
                // Keep suppressing auto-uppercase while the user is typing an ellipsis.
                upperCaseEllipsisContinuation = true
            } else if isSentenceTerminator(data, capsStatus) {
                upperCaseStatus = 2
                upperCaseNeedsSpaceConfirm = (data != KEY_ENTER && data != KEY_RETURN)
                upperCaseEllipsisContinuation = false
            } else if previousUpperCaseStatus > 0 && isUppercaseSkippablePunctuation(data, capsStatus) {
                // Keep pending
                upperCaseStatus = previousUpperCaseStatus
                upperCaseNeedsSpaceConfirm = previousUpperCaseNeedsSpaceConfirm
                upperCaseEllipsisContinuation = false
            } else {
                upperCaseStatus = 0
                upperCaseEllipsisContinuation = false
            }
        }
    }

    // MARK: - Space handler

    func handleSpace(state: VKeyEventState, data: UInt16) {
        // A non-zero spaceCount on entry means the previous key was also a
        // space with no character between them. With macOS "double-space adds
        // a period" active, that pair becomes ". " in the destination app, so
        // this second space acts as a completed sentence terminator.
        let isConsecutiveSpace = spaceCount > 0

        // EngineKeyHandleEventSpaceDecision.inc
        if phtvRuntimeUseMacroEnabled() != 0 && !hasHandledMacro &&
            (findMacro(&hMacroKey, &hMacroData) || (!hMacroRawKey.isEmpty && hMacroRawKey != hMacroKey && findMacro(&hMacroRawKey, &hMacroData))) {
            hCode = HookCodeState.replaceMacro.rawValue
            hBPC = hMacroKey.count; spaceCount += 1
        } else if autoEnglishSessionActive {
            finishWordShownAsTyped(HookCodeState.restore.rawValue)
            spaceCount += 1
        } else if (phtvRuntimeQuickStartConsonantEnabled() != 0 || phtvRuntimeQuickEndConsonantEnabled() != 0) &&
                    !tempDisableKey && checkQuickConsonant() {
            spaceCount += 1
        } else if composeVietnameseAtLast(HookCodeState.restore.rawValue) {
            spaceCount += 1
        } else if phtvRuntimeAutoRestoreEnglishWordEnabled() != 0 && idx > 0 {
            if isSpellCheckingEnabled() { checkSpelling(forceCheckVowel: true) }
            let decision = evaluateAutoRestoreEnglishDecision()
            if applyAutoRestoreEnglishDecision(
                decision,
                handleCode: HookCodeState.restore.rawValue
            ) {
                idx = hNCC
                spaceCount += 1
            } else if tempDisableKey && !hasHandledMacro {
                if !(phtvRuntimeRestoreIfWrongSpellingEnabled() != 0 && checkRestoreIfWrongSpelling(HookCodeState.restore.rawValue)) {
                    hCode = HookCodeState.doNothing.rawValue
                }
                spaceCount += 1
            } else {
                hCode = HookCodeState.doNothing.rawValue
                spaceCount += 1
            }
        } else if tempDisableKey && !hasHandledMacro {
            if !(phtvRuntimeRestoreIfWrongSpellingEnabled() != 0 && checkRestoreIfWrongSpelling(HookCodeState.restore.rawValue)) {
                hCode = HookCodeState.doNothing.rawValue
            }
            spaceCount += 1
        } else {
            hCode = HookCodeState.doNothing.rawValue; spaceCount += 1
        }

        // EngineKeyHandleEventSpaceFinalize.inc
        if phtvRuntimeUseMacroEnabled() != 0 { hMacroKey.removeAll(); hMacroRawKey.removeAll(); hasHandledMacro = false }
        if snapshotUpperCaseFirstChar != 0 && phtvRuntimeUpperCaseExcludedForVietnamese() == 0 {
            if isConsecutiveSpace && phtvRuntimeDoubleSpacePeriodEnabled() != 0 {
                // macOS turned this second space into ". "; treat it as a
                // fully confirmed sentence terminator so the next word is
                // auto-capitalized just like typing "period + space".
                upperCaseStatus = 2
                upperCaseNeedsSpaceConfirm = false
                upperCaseEllipsisContinuation = false
            } else if upperCaseNeedsSpaceConfirm {
                upperCaseNeedsSpaceConfirm = false
            }
        }
        if spaceCount == 1 {
            if !specialChar.isEmpty { saveSpecialChar() } else { saveWord() }
        }
        closeWord()
        setSpellCheckingEnabled(useSpellCheckingBefore)
        willTempOffEngine = false
    }

    // MARK: - Delete handler

    func handleDelete() {
        defer { rebuildMacroKeys() }
        hCode = HookCodeState.doNothing.rawValue; hExt = 2
        if takeBackLastKey() { return }
        tempDisableKey = false
        // After editing back into an auto-detected word, resume normal Telex
        // decisions for whatever the user types next.
        stopShowingWordAsTyped()
        hasQuickTelexExpansionInSession = false
        if !specialChar.isEmpty {
            specialChar.removeLast()
            if specialChar.isEmpty { restoreLastTypingState() }
        } else if spaceCount > 0 {
            spaceCount -= 1
            if spaceCount == 0 { restoreLastTypingState() }
        } else {
            let shown = shownWord()
            if idx > 0 {
                idx -= 1
                if !longWordHelper.isEmpty {
                    for i in stride(from: ENGINE_MAX_BUFF - 1, through: 1, by: -1) { typingWord[i] = typingWord[i - 1] }
                    typingWord[0] = longWordHelper.removeLast()
                    idx += 1
                }
                rebuildKeyStates()
                if isSpellCheckingEnabled() { checkSpelling() }
            }
            hBPC = 0; hNCC = 0; hExt = 2
            if idx == 0 {
                let savedStatus = upperCaseStatus
                let savedSpaceConfirm = upperCaseNeedsSpaceConfirm
                let savedEllipsisContinuation = upperCaseEllipsisContinuation
                startNewSession()
                upperCaseStatus = savedStatus
                upperCaseNeedsSpaceConfirm = savedSpaceConfirm
                upperCaseEllipsisContinuation = savedEllipsisContinuation
                specialChar.removeAll(); restoreLastTypingState()
            } else {
                checkGrammar(deltaBackSpace: 1)
                alignOutput(withShown: shown, key: KEY_DELETE)
            }
        }
    }

    // MARK: - Output check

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
    private func alignOutput(withShown shown: [UInt32], key: UInt16) {
        let wanted = shownWord()
        var result = shown
        switch hCode {
        case HookCodeState.doNothing.rawValue:
            if key == KEY_DELETE { result.removeLast(min(1, result.count)) } else { result.append(UInt32(key) | (isCaps ? CAPS_MASK : 0)) }
        case HookCodeState.willProcess.rawValue, HookCodeState.restore.rawValue:
            guard hBPC <= result.count, hNCC <= hData.count else { result = []; break }
            result.removeLast(hBPC)
            for i in stride(from: hNCC - 1, through: 0, by: -1) { result.append(hData[i]) }
            if hCode == HookCodeState.restore.rawValue { result.append(UInt32(key) | (isCaps ? CAPS_MASK : 0)) }
        default:
            return
        }
        guard result != wanted else { return }

        let kept = zip(shown, wanted).prefix { $0 == $1 }.count
        let deleted = shown.count - kept
        let added = Array(wanted[kept...])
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

    // MARK: - Main flow handler

    /// While the typed word is still a prefix of a macOS Text Replacement
    /// shortcut in a native-replacement context, pass the physical key through
    /// unchanged so Telex (dd/aa/ow/...) cannot alter the shortcut before macOS
    /// sees its delimiter. The key is still recorded in the typing buffer, so
    /// the word composes normally once it stops matching a shortcut.
    private func keepsNativeTextReplacementPrefixRaw(_ data: UInt16) -> Bool {
        guard phtvRuntimeNativeSystemTextReplacementEnabled() != 0,
              phtvRuntimeUseMacroEnabled() != 0 else { return false }
        let rawKey = UInt32(data) | (isCaps ? CAPS_MASK : 0)
        var rawMacroPrefix = hMacroRawKey
        rawMacroPrefix.append(rawKey)
        let isNativeReplacementPrefix = rawMacroPrefix.withUnsafeBufferPointer { ptr in
            phtvHasNativeTextReplacementPrefix(ptr.baseAddress, Int32(ptr.count)) != 0
        }
        guard isNativeReplacementPrefix else { return false }

        hCode = HookCodeState.doNothing.rawValue
        hBPC = 0; hNCC = 0; hExt = 3
        insertKey(data, isCaps)
        // The caller returns before its macro bookkeeping. Keep both macro
        // buffers in sync so the complete shortcut is still recognized when
        // its delimiter arrives.
        hMacroKey.append(rawKey)
        hMacroRawKey.append(rawKey)
        return true
    }

    func handleMainFlow(state: VKeyEventState, data: UInt16, otherControlKey: Bool) {
        if willTempOffEngine {
            // These letters are not followed, so what came before them no
            // longer says what is next to the cursor.
            startNewSession()
            specialChar.removeAll(); typingStates.removeAll()
            hMacroKey.removeAll(); hMacroRawKey.removeAll()
            hCode = HookCodeState.doNothing.rawValue; hExt = 3
            return
        }

        if spaceCount > 0 {
            hBPC = 0; hNCC = 0; hExt = 0
            let savedSpaceCount = spaceCount
            let savedUpperCaseStatus = upperCaseStatus
            let savedSpaceConfirm = upperCaseNeedsSpaceConfirm
            let savedEllipsisContinuation = upperCaseEllipsisContinuation
            startNewSession()
            upperCaseStatus = savedUpperCaseStatus
            upperCaseNeedsSpaceConfirm = savedSpaceConfirm
            upperCaseEllipsisContinuation = savedEllipsisContinuation
            saveWord(UInt32(KEY_SPACE), savedSpaceCount)
        } else if !specialChar.isEmpty {
            saveSpecialChar()
        }

        let shown = shownWord(), wordBeforeKey = typedWord
        insertState(data, isCaps)
        composedReading?.type(UInt32(data) | (isCaps ? CAPS_MASK : 0))
        // Runs after the session bookkeeping above: a key typed right after a
        // space belongs to a new word, not to the one before it (issue #244).
        if keepsNativeTextReplacementPrefixRaw(data) { return }
        let wasAutoEnglishSessionActive = autoEnglishSessionActive

        // Spell gate (EngineKeyHandleEventMainFlowSpellGate.inc)
        let allowMarkDespiteTempDisable = isMarkKey(data)
        var allowVowelChangeDespiteTempDisable = false
        if tempDisableKey && isSpecialKey(data) && !allowMarkDespiteTempDisable {
            if isKeyDouble(data) || isKeyW(data) || isBracketKey(data) {
                var hasToneOrDiacritic = false
                for scan in 0..<idx where (typingWord[scan] & (MARK_MASK | TONE_MASK | TONEW_MASK)) != 0 {
                    hasToneOrDiacritic = true; break
                }
                allowVowelChangeDespiteTempDisable = hasToneOrDiacritic
            }
        }
        var allowSpecialDespiteTempDisable = allowMarkDespiteTempDisable || allowVowelChangeDespiteTempDisable ||
            (isKeyD(data) && takesLateD)
        if isSpellCheckingEnabled() && allowSpecialDespiteTempDisable {
            checkSpelling(forceCheckVowel: true)
            if tempDisableKey && allowMarkDespiteTempDisable {
                var hasToneWTransform = false
                if idx > 0 {
                    for scan in 0..<idx where (typingWord[scan] & TONEW_MASK) != 0 {
                        hasToneWTransform = true
                        break
                    }
                }
                let allowElongatedTonePlacement = canFixVowelWithDiacriticsForElongatedMark(data)
                let allowToneOnInvalidVowel =
                    spellingOK &&
                    !spellingVowelOK &&
                    canFixVowelWithDiacriticsForMark()
                let allowToneOnInvalidEndConsonant = !spellingOK && spellingVowelOK && hasToneWTransform
                let allowToneOnTransformedVietnamesePrefix =
                    hasVietnameseTransformsInTypingWord(idx) &&
                    canFixVowelWithDiacriticsForMark()
                let allowMarkedElongatedToneUpdate = hasMarkedElongatedTrailingVowelForMark(data)
                let allowToneOnInvalid =
                    allowToneOnInvalidVowel ||
                    allowToneOnInvalidEndConsonant ||
                    hasToneWTransform ||
                    allowElongatedTonePlacement ||
                    allowMarkedElongatedToneUpdate ||
                    allowToneOnTransformedVietnamesePrefix
                if !allowToneOnInvalid { allowSpecialDespiteTempDisable = false }
            }
        }

        // Decision (EngineKeyHandleEventMainFlowDecision.inc)
        let quickTelexEnabled = phtvRuntimeQuickTelexEnabled() != 0
        let freeMarkEnabled = phtvRuntimeFreeMarkEnabled() != 0
        let bypassSpecialForEnglishConflict = wasAutoEnglishSessionActive
            ? false
            : shouldBypassSpecialKeyForEnglishWordConflict(data)

        if wasAutoEnglishSessionActive {
            hCode = HookCodeState.doNothing.rawValue; hBPC = 0; hNCC = 0; hExt = 3
            insertKey(data, isCaps)
        } else if !bypassSpecialForEnglishConflict, composeVietnameseAfterAll(data) {
            // `alignOutput` below sends what changes on screen.
            hCode = HookCodeState.doNothing.rawValue; hBPC = 0; hNCC = 0; hExt = 3
            isChanged = true
        } else if bypassSpecialForEnglishConflict || !isSpecialKey(data) || (tempDisableKey && !allowSpecialDespiteTempDisable)
                    || tookToneKeyAsLetter && !isMarkKey(data) && detectorBeginsEnglishWord(Array(keyStates.prefix(stateIdx))) {
            if quickTelexEnabled && isQuickTelexKey(data) {
                handleQuickTelex(data, isCaps)
                recordQuickTelexMacroKey(data, isCaps)
                return
            } else {
                hCode = HookCodeState.doNothing.rawValue; hBPC = 0; hNCC = 0; hExt = 3
                insertKey(data, isCaps)
                if bypassSpecialForEnglishConflict && isMarkKey(data) { tookToneKeyAsLetter = true }
            }
        } else {
            hCode = HookCodeState.doNothing.rawValue; hBPC = 0; hNCC = 0; hExt = 3
            handleMainKey(data, isCaps)
        }

        // Post (EngineKeyHandleEventMainFlowPost.inc)
        if !wasAutoEnglishSessionActive &&
            !freeMarkEnabled &&
            !isKeyD(data) {
            if hCode == HookCodeState.doNothing.rawValue { checkGrammar(deltaBackSpace: -1) } else { checkGrammar(deltaBackSpace: 0) }
        }

        if hCode == HookCodeState.restore.rawValue { insertKey(data, isCaps) }

        if snapshotUpperCaseFirstChar != 0 && phtvRuntimeUpperCaseExcludedForVietnamese() == 0 {
            if idx == 1 && upperCaseStatus == 2 && !upperCaseNeedsSpaceConfirm {
                upperCaseFirstCharacter(); shouldUpperCaseEnglishRestore = true
            }
            upperCaseStatus = 0
            upperCaseNeedsSpaceConfirm = false
            upperCaseEllipsisContinuation = false
        }

        chooseReading(wordBeforeKey: wordBeforeKey)
        alignOutput(withShown: shown, key: data)
        rebuildMacroKeys()

        if isBracketKey(data) && (isBracketKey(UInt16(hData[0] & CHAR_MASK)) || runtimeInputTypeSnapshot == 2 || runtimeInputTypeSnapshot == 3) {
            if idx - (hCode == HookCodeState.willProcess.rawValue ? hBPC : 0) > 0 {
                idx -= 1; saveWord()
            }
            idx = 0; tempDisableKey = false; stateIdx = 0; hExt = 3
            specialChar.append(UInt32(data) | (isCaps ? CAPS_MASK : 0))
        }
    }
}

// MARK: - Module-level singleton + lock

private final class EngineStateBox: @unchecked Sendable {
    let lock = NSLock()
    let engine = PHTVVietnameseEngine()
}

private let engineState = EngineStateBox()

private func withEngineState<T>(_ body: (PHTVVietnameseEngine) -> T) -> T {
    engineState.lock.lock()
    defer { engineState.lock.unlock() }
    return body(engineState.engine)
}

// MARK: - Public C bridge functions (called from PHTVEngineBridgeExports.swift via @_cdecl)

func engineHandleEvent(_ event: Int32, _ state: Int32, _ data: UInt16, _ capsStatus: UInt8, _ otherControlKey: Int32) {
    withEngineState { engine in
        guard let ev = VKeyEvent(rawValue: event), let st = VKeyEventState(rawValue: state) else { return }
        engine.vKeyHandleEvent(event: ev, state: st, data: data, capsStatus: capsStatus, otherControlKey: otherControlKey != 0)
    }
}

func engineHandleEnglishMode(_ state: Int32, _ data: UInt16, _ isCaps: Int32, _ otherControlKey: Int32) {
    withEngineState { engine in
        guard let st = VKeyEventState(rawValue: state) else { return }
        engine.vEnglishMode(state: st, data: data, isCaps: isCaps != 0, otherControlKey: otherControlKey != 0)
    }
}

func enginePrimeUpperCaseFirstChar() {
    withEngineState { engine in
        engine.vPrimeUpperCaseFirstChar()
    }
}

func engineRestoreToRawKeys() -> Int32 {
    withEngineState { engine in
        engine.vRestoreToRawKeys() ? 1 : 0
    }
}

func engineTempOffSpellChecking() {
    withEngineState { engine in
        engine.vTempOffSpellChecking()
    }
}

func engineTempOff(_ off: Int32) {
    withEngineState { engine in
        engine.vTempOffEngine(off != 0)
    }
}

func engineSetCheckSpelling() {
    withEngineState { engine in
        engine.vSetCheckSpelling()
    }
}

func engineStartNewSession() {
    withEngineState { engine in
        engine.startNewSession()
    }
}

func engineResetInputSession() {
    withEngineState { engine in
        engine.resetInputSession()
    }
}

func engineInitialize() {
    withEngineState { engine in
        engine.vKeyInit()
    }
}

/// Immutable copy of the engine hook output, captured under a single lock
/// acquisition so per-keystroke consumers avoid re-locking for every field.
struct PHTVEngineHookSnapshot {
    let code: Int32
    let extCode: Int32
    let backspaceCount: Int32
    let newCharCount: Int32
    let chars: [UInt32]

    func char(at index: Int) -> UInt32 {
        guard index >= 0 && index < chars.count else { return 0 }
        return chars[index]
    }
}

func engineHookResultSnapshot() -> PHTVEngineHookSnapshot {
    withEngineState { engine in
        PHTVEngineHookSnapshot(
            code: engine.hCode,
            extCode: engine.hExt,
            backspaceCount: Int32(engine.hBPC),
            newCharCount: Int32(engine.hNCC),
            chars: engine.hData)
    }
}

func engineHookMacroSnapshot() -> [UInt32] {
    withEngineState { engine in
        engine.hMacroData
    }
}

func engineHookCode() -> Int32 {
    withEngineState { engine in
        engine.hCode
    }
}
func engineHookExtCode() -> Int32 {
    withEngineState { engine in
        engine.hExt
    }
}
func engineHookBackspaceCount() -> Int32 {
    withEngineState { engine in
        Int32(engine.hBPC)
    }
}
func engineHookSetBackspaceCount(_ count: UInt8) {
    withEngineState { engine in
        engine.hBPC = Int(count)
    }
}
func engineHookNewCharCount() -> Int32 {
    withEngineState { engine in
        Int32(engine.hNCC)
    }
}
func engineHookCharAt(_ index: Int32) -> UInt32 {
    withEngineState { engine in
        guard index >= 0 && Int(index) < ENGINE_MAX_BUFF else { return 0 }
        return engine.hData[Int(index)]
    }
}
func engineHookMacroDataSize() -> Int32 {
    withEngineState { engine in
        Int32(engine.hMacroData.count)
    }
}
func engineHookMacroDataAt(_ index: Int32) -> UInt32 {
    withEngineState { engine in
        guard index >= 0 && Int(index) < engine.hMacroData.count else { return 0 }
        return engine.hMacroData[Int(index)]
    }
}
