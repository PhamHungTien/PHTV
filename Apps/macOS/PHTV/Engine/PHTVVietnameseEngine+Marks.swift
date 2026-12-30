//
//  PHTVVietnameseEngine+Marks.swift
//  PHTV
//
//  Hats, hooks and the bar of "đ": what a key for one does to the word.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

extension PHTVVietnameseEngine {
    /// A key that makes a mark. It changes the word, or it is a letter when
    /// there is nothing to change.
    func handleMainKey(_ data: UInt16, _ isCaps: Bool) {
        if isKeyZ(data) {
            if !removeMark() { insertKey(data, isCaps) }
        } else if data == KEY_LEFT_BRACKET {
            checkForStandaloneChar(data, isCaps, KEY_O)
        } else if data == KEY_RIGHT_BRACKET {
            checkForStandaloneChar(data, isCaps, KEY_U)
        } else if isKeyD(data) {
            let follows = idx >= 2 && chr(idx - 1) == KEY_D && isConsonant(chr(idx - 2))
            if follows || takesLateD || vnConsonantD.contains(where: { takesMark(of: data, after: $0) }) {
                insertD()
            } else {
                insertKey(data, isCaps)
            }
        } else if let tone = markMask(for: data) {
            handleTone(tone, data, isCaps)
        } else if tryExpandMarkedAOEElongation(data, isCaps) {
            return
        } else if shouldAppendRawElongatedVowel(data) || !handleHatOrHook(data, isCaps) {
            if data == KEY_W && settings.inputType != VKeyInputType.simpleTelex1.rawValue {
                checkForStandaloneChar(data, isCaps, KEY_U)
            } else {
                insertKey(data, isCaps)
            }
        }
    }

    /// Whether the word ends like this, with a vowel that can take the mark
    /// of this key.
    func takesMark(of key: UInt16, after ending: [UInt16]) -> Bool {
        guard idx >= ending.count else { return false }
        // The "u" of "qu" belongs to the consonant.
        if idx >= 2 && chr(idx - 1) == KEY_U && chr(idx - 2) == KEY_Q { return false }
        let ignored = settings.quickEndConsonant != 0 ? END_CONSONANT_MASK : 0
        let start = idx - ending.count
        for (index, letter) in ending.enumerated() where letter & ~ignored != chr(start + index) { return false }

        // "c" and "t" go with sắc and nặng only.
        if ending.count > 1, let tone = markMask(for: key), tone != MARK1_MASK, tone != MARK5_MASK {
            if ending[1] == KEY_C || ending[1] == KEY_T { return false }
            if ending.count > 2 && ending[2] == KEY_T { return false }
        }
        // The first of two like vowels is not where the mark goes, unless
        // there are three: "đooong".
        if start > 0 && chr(start - 1) == chr(start) && (typingWord[start - 1] | typingWord[start]) & (TONE_MASK | TONEW_MASK) == 0 {
            return isMarkKey(key) && start + 1 < idx && chr(start - 1) == chr(start + 1)
        }
        return true
    }

    // MARK: - Hats and hooks

    /// False when no vowel takes the mark.
    private func handleHatOrHook(_ data: UInt16, _ isCaps: Bool) -> Bool {
        var vowel = data
        if isVNI {
            // A digit says which mark, the word says which vowel.
            if let index = (0..<idx).last(where: { [KEY_O, KEY_A, KEY_E].contains(chr($0)) }) { VEI = index }
            vowel = isKeyW(data) ? KEY_W : chr(VEI)
        }
        guard vnVowelPatterns[vowel]?.contains(where: { takesMark(of: data, after: $0) }) == true else { return false }
        if isKeyDouble(data) {
            insertAOE(vowel)
            return true
        }
        if isVNI {
            if let index = (0..<idx).last(where: { [KEY_O, KEY_U, KEY_A, KEY_E].contains(chr($0)) }) { VEI = index }
            // 7 is for "ơ" and "ư", 8 for "ă".
            if data == KEY_7 && chr(VEI) == KEY_A && !(VEI >= 1 && chr(VEI - 1) == KEY_U) { return false }
            if data == KEY_8 && (chr(VEI) == KEY_O || chr(VEI) == KEY_U) { return false }
        }
        return insertW()
    }

    private func insertAOE(_ data: UInt16) {
        findAndCalculateVowel()
        let shouldPreserveEarlierMarkedVowelForCycle =
            VEI == idx - 1 &&
            chr(idx - 1) == data &&
            (typingWord[idx - 1] & (MARK_MASK | TONE_MASK | TONEW_MASK)) == 0 &&
            // "uê", "iê" and "uô" are rimes of their own and take the tone.
            (data == KEY_A || (data == KEY_E && chr(idx - 2) == KEY_O)) &&
            (VSI..<(idx - 1)).contains { (typingWord[$0] & MARK_MASK) != 0 }
        for ii in VSI...VEI { removeHook(at: ii) }
        hCode = HookCodeState.willProcess.rawValue
        let index = (0..<idx).last { chr($0) == data }
        if let index {
            if (typingWord[index] & TONE_MASK) != 0 {
                hCode = HookCodeState.restore.rawValue
                typingWord[index] &= ~TONE_MASK
                if data != KEY_O { tempDisableKey = true }
            } else {
                typingWord[index] |= TONE_MASK
                typingWord[index] &= ~TONEW_MASK
                if shouldPreserveEarlierMarkedVowelForCycle && index == idx - 1 {
                    skipGrammarMarkNormalizationOnce = true
                }
            }
        }
        report(from: index ?? 0)
    }

    /// Undoes the hook of one letter. A "w" typed on its own became "ư", so it
    /// turns back into "w", not into a "u" nobody typed.
    private func removeHook(at index: Int) {
        if (typingWord[index] & STANDALONE_MASK) != 0 && chr(index) == KEY_U {
            typingWord[index] = UInt32(KEY_W) | (typingWord[index] & CAPS_MASK)
        } else {
            typingWord[index] &= ~(TONEW_MASK | STANDALONE_MASK)
        }
    }

    /// False when the vowels take no hook.
    private func insertW() -> Bool {
        findAndCalculateVowel()
        for ii in VSI...VEI { typingWord[ii] &= ~TONE_MASK }
        if vowelCount > 1 { return insertWIntoVowels() }

        hCode = HookCodeState.willProcess.rawValue
        for ii in (VSI..<idx).reversed() where [KEY_A, KEY_U, KEY_O].contains(chr(ii)) {
            guard (typingWord[ii] & TONEW_MASK) != 0 else {
                typingWord[ii] |= TONEW_MASK
                typingWord[ii] &= ~TONE_MASK
                continue
            }
            let caps = typingWord[ii] & CAPS_MASK
            if (typingWord[ii] & STANDALONE_MASK) == 0 {
                hCode = HookCodeState.restore.rawValue
                typingWord[ii] &= ~TONEW_MASK
            } else if chr(ii) == KEY_U {
                // A second "w" makes a "w" of the "ư" the first one typed.
                hCode = HookCodeState.willProcess.rawValue
                typingWord[ii] = UInt32(KEY_W) | caps
            } else if chr(ii) == KEY_O {
                hCode = HookCodeState.restore.rawValue
                typingWord[ii] = UInt32(KEY_O) | caps
            }
            tempDisableKey = true
        }
        report(from: VSI)
        return true
    }

    /// "uo" is "ươ" but "quơ" and "thuở", "ua" is "ưa", "oa" is "oă"…
    private func insertWIntoVowels() -> Bool {
        let first = VSI, second = VSI + 1
        func hasHook(_ index: Int) -> Bool { (typingWord[index] & TONEW_MASK) != 0 }
        hCode = HookCodeState.willProcess.rawValue

        var isUndone = hasHook(first) && (hasHook(second) || chr(second) == KEY_I || chr(second) == KEY_A)
        if !isUndone {
            switch (chr(first), chr(second)) {
            case (KEY_U, KEY_O):
                let isThu = first >= 2 && typingWord[first - 2] == UInt32(KEY_T) && typingWord[first - 1] == UInt32(KEY_H)
                let isQuo = first >= 1 && typingWord[first - 1] == UInt32(KEY_Q)
                if isThu || isQuo {
                    if hasHook(second) { isUndone = true; break }
                    typingWord[second] |= TONEW_MASK
                    if isThu && second + 1 < idx && chr(second + 1) == KEY_N { typingWord[first] |= TONEW_MASK }
                } else if hasHook(second) {
                    isUndone = true
                } else {
                    typingWord[first] |= TONEW_MASK
                    typingWord[second] |= TONEW_MASK
                }
            case (KEY_U, KEY_A), (KEY_U, KEY_I), (KEY_U, KEY_U), (KEY_O, KEY_I):
                if hasHook(first) { isUndone = true } else { typingWord[first] |= TONEW_MASK }
            case (KEY_I, KEY_O), (KEY_O, KEY_A):
                if hasHook(second) { isUndone = true } else { typingWord[second] |= TONEW_MASK }
            default:
                tempDisableKey = true
                hCode = HookCodeState.doNothing.rawValue
                return false
            }
        }
        if isUndone {
            hCode = HookCodeState.restore.rawValue
            for ii in VSI..<idx { removeHook(at: ii) }
            tempDisableKey = true
        }
        report(from: VSI)
        return true
    }

    // MARK: - Đ

    /// The word is a "d" and a whole rime, so a "d" typed last makes it "đ"
    /// whatever the rime is: "duynhd", "điếng" as "diengsde".
    var takesLateD: Bool {
        guard idx > 1, typingWord[0] & ~CAPS_MASK == UInt32(KEY_D) else { return false }
        return PHTVVietnameseSyllable.bareRimes.contains(lowercaseText((1..<idx).map { chr($0) }))
    }

    private func insertD() {
        hCode = HookCodeState.willProcess.rawValue
        let index = (0..<idx).last { chr($0) == KEY_D }
        if let index {
            if (typingWord[index] & TONE_MASK) != 0 {
                hCode = HookCodeState.restore.rawValue
                typingWord[index] &= ~TONE_MASK
                tempDisableKey = true
            } else {
                typingWord[index] |= TONE_MASK
            }
        }
        report(from: index ?? 0)
    }

    // MARK: - "ơ" and "ư" typed as letters

    private func checkForStandaloneChar(_ data: UInt16, _ isCaps: Bool, _ keyWillReverse: UInt16) {
        // "[" with Caps Lock on is "[", but the letter it makes is "Ơ".
        let isCapital = isCaps || isCapsLockOn
        if idx > 0 && chr(idx - 1) == keyWillReverse && (typingWord[idx - 1] & TONEW_MASK) != 0 {
            hCode = HookCodeState.willProcess.rawValue
            hBPC = 1; hNCC = 1
            typingWord[idx - 1] = UInt32(data) | (isCaps ? CAPS_MASK : 0)
            hData[0] = get(typingWord[idx - 1])
        } else if idx > 0 && chr(idx - 1) == KEY_U && keyWillReverse == KEY_O {
            insertKey(keyWillReverse, isCapital)
            makeLastLetterStandalone(keyWillReverse, isCapital)
        } else if idx == 0 || idx == 1 && !vnStandaloneWBad.contains(chr(0))
                    || idx == 2 && vnDoubleWAllowed.contains(where: { $0 == [chr(0), chr(1)] }) {
            insertKey(data, isCaps, false)
            makeLastLetterStandalone(keyWillReverse, isCapital)
        } else {
            insertKey(data, isCaps)
        }
    }

    private func makeLastLetterStandalone(_ key: UInt16, _ isCaps: Bool) {
        hCode = HookCodeState.willProcess.rawValue
        hBPC = 0; hNCC = 1; hExt = HookKeyKind.addedLetter.rawValue
        typingWord[idx - 1] = UInt32(key) | TONEW_MASK | STANDALONE_MASK | (isCaps ? CAPS_MASK : 0)
        hData[0] = get(typingWord[idx - 1])
    }

    // MARK: - Vowels held for effect: "nhéee", "ồôôi"

    private func shouldAppendRawElongatedVowel(_ data: UInt16) -> Bool {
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

        if typingWord[runStart..<idx].contains(where: { ($0 & MARK_MASK) != 0 }) {
            // O-family vowels need to preserve the full Telex cycle first:
            //   ọ + o -> ộ
            //   ộ + o -> ọo
            //   ọo + o -> ọoo
            // The others are held as soon as the syllable has a tone.
            if data == KEY_O { return runLength >= 2 }
            if data == KEY_A || data == KEY_E { return true }
        }

        // "ừa" + "aaa" stays "ừaaaa". The first letter must have a tone and
        // be "ư" or "ơ": "churaan" still reaches "chuẩn" with its plain "ủ".
        return (data == KEY_A || data == KEY_E)
            && typingWord[..<runStart].contains { ($0 & MARK_MASK) != 0 && ($0 & TONEW_MASK) != 0 }
    }

    private func tryExpandMarkedAOEElongation(_ data: UInt16, _ isCaps: Bool) -> Bool {
        guard (data == KEY_A || data == KEY_E), idx > 0, chr(idx - 1) == data, !(idx > 1 && chr(idx - 2) == data) else { return false }

        let trailing = typingWord[idx - 1]
        guard (trailing & MARK_MASK) != 0 else { return false }
        guard (trailing & TONE_MASK) != 0, (trailing & TONEW_MASK) == 0 else { return false }
        guard idx + 1 < ENGINE_MAX_BUFF else { return false }

        findAndCalculateVowel()
        let deleted = idx - VSI
        typingWord[idx - 1] &= ~TONE_MASK
        for _ in 0..<2 {
            setKeyData(idx, data, isCaps)
            idx += 1
        }
        hCode = HookCodeState.willProcess.rawValue
        hExt = HookKeyKind.none.rawValue
        report(from: VSI)
        hBPC = deleted
        return true
    }

    // MARK: - Quick Telex

    /// "cc" is "ch", "nn" is "ng"…
    func handleQuickTelex(_ data: UInt16, _ isCaps: Bool) {
        guard let second = vnQuickTelex[data]?[1] else { return }
        hasQuickTelexExpansionInSession = true
        // The first key of the pair is on screen already, with its own case.
        hCode = HookCodeState.willProcess.rawValue
        hBPC = 0; hNCC = 1; hExt = HookKeyKind.addedLetter.rawValue
        hData[0] = UInt32(second) | (isCaps ? CAPS_MASK : 0)
        insertKey(second, isCaps, false)
    }

    // MARK: - Helpers

    /// The app has to replace the word from this letter on.
    func report(from index: Int) {
        hBPC = idx - index
        hNCC = hBPC
        for ii in index..<idx { hData[idx - 1 - ii] = get(typingWord[ii]) }
    }

    func lowercaseText(_ keys: [UInt16]) -> String {
        String(decoding: keys.map { EngineMacroKeyMap.character(for: UInt32($0)) }, as: UTF16.self)
    }
}
