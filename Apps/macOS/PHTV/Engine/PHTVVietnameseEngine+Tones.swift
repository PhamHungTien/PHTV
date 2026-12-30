//
//  PHTVVietnameseEngine+Tones.swift
//  PHTV
//
//  Tones: which vowel takes them, and where they go when the word grows.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

extension PHTVVietnameseEngine {
    // MARK: - A key for a tone

    func handleTone(_ tone: UInt32, _ data: UInt16, _ isCaps: Bool) {
        // "ưu" takes it on the "ư".
        if idx >= 2 && chr(idx - 1) == KEY_U && chr(idx - 2) == KEY_U &&
           (typingWord[idx - 2] & TONEW_MASK) != 0 && (typingWord[idx - 1] & TONEW_MASK) == 0 {
            setTone(tone, at: idx - 2)
            return
        }
        if vnVowelForMark.contains(where: { takesMark(of: data, after: $0) }) {
            insertMark(tone)
        } else if tryInsertMarkForElongatedTrailingVowel(data) {
            return
        } else if let index = (0..<idx).last(where: { (typingWord[$0] & TONEW_MASK) != 0 }) {
            setTone(tone, at: index)
        } else {
            insertKey(data, isCaps)
        }
    }

    private func setTone(_ tone: UInt32, at index: Int) {
        typingWord[index] = typingWord[index] & ~MARK_MASK | tone
        hCode = HookCodeState.willProcess.rawValue
        report(from: 0)
    }

    /// Puts a tone on the right vowel, or takes it away when it is there.
    func insertMark(_ tone: UInt32, canModifyFlag: Bool = true) {
        vowelCount = 0
        if canModifyFlag { hCode = HookCodeState.willProcess.rawValue }
        findAndCalculateVowel()
        VWSM = 0

        if vowelCount <= 1 {
            // "gi" and "qu" inside a word leave the start of the vowel unset.
            if vowelCount == 0 { VSI = VEI }
            VWSM = VEI
        } else {
            if settings.useModernOrthography == 0 { handleOldMark() } else { handleModernMark() }
            if (typingWord[VEI] & (TONE_MASK | TONEW_MASK)) != 0 { VWSM = VEI }
        }

        let isTakenBack = (typingWord[VWSM] & tone) != 0
        if isTakenBack {
            if canModifyFlag { hCode = HookCodeState.restore.rawValue }
            tempDisableKey = true
        }
        for ii in VSI..<idx { typingWord[ii] &= ~MARK_MASK }
        if !isTakenBack { typingWord[VWSM] = typingWord[VWSM] & ~MARK_MASK | tone }

        let changed = idx - VWSM
        report(from: VSI)
        if isTakenBack {
            hBPC = changed
            hNCC = changed
        }
    }

    /// Takes the tone away. False when there is none.
    func removeMark() -> Bool {
        findAndCalculateVowel(forGrammar: true)
        // A word whose only vowel is the "u" of "qu" has VSI after VEI.
        let start = min(VSI, VEI)
        let vowels = start..<min(idx, VEI + 1)
        guard typingWord[vowels].contains(where: { ($0 & MARK_MASK) != 0 }) else {
            hCode = HookCodeState.doNothing.rawValue
            return false
        }
        for i in vowels { typingWord[i] &= ~MARK_MASK }
        hCode = HookCodeState.willProcess.rawValue
        report(from: start)
        return true
    }

    // MARK: - The vowels of the word

    func findAndCalculateVowel(forGrammar: Bool = false) {
        vowelCount = 0; VSI = 0; VEI = 0
        for i in (0..<idx).reversed() {
            if isConsonant(chr(i)) {
                if vowelCount > 0 { break }
                continue
            }
            if vowelCount == 0 { VEI = i }
            // The vowels of "gi" and "qu" belong to the consonant.
            if !forGrammar, chr(i) == KEY_I && chr(i - 1) == KEY_G || chr(i) == KEY_U && chr(i - 1) == KEY_Q { break }
            VSI = i
            vowelCount += 1
        }
        if VSI >= 1 && chr(VSI) == KEY_U && chr(VSI - 1) == KEY_Q {
            VSI += 1
            vowelCount -= 1
        }
    }

    private func canHasEndConsonant() -> Bool {
        for pattern in vnVowelCombine[chr(VSI)] ?? [] {
            let vowels = pattern.dropFirst()
            guard VSI + vowels.count - 1 <= VEI, zip(typingWord[VSI...], vowels).allSatisfy({ letter, vowel in
                letter & (CHAR_MASK | TONE_MASK | TONEW_MASK) == vowel
            }) else { continue }
            return pattern[0] == 1
        }
        return false
    }

    /// Whether the vowels can still become a combination that exists: "uo"
    /// can become "ươ" and "uô".
    func canFixVowelWithDiacriticsForMark() -> Bool {
        let savedVowelCount = vowelCount, savedVSI = VSI, savedVEI = VEI
        findAndCalculateVowel()
        defer { vowelCount = savedVowelCount; VSI = savedVSI; VEI = savedVEI }
        guard vowelCount > 0, let patterns = vnVowelCombine[chr(VSI)] else { return false }
        return patterns.contains { pattern in
            pattern.count - 1 >= vowelCount && (0..<vowelCount).allSatisfy { index in
                let expected = pattern[index + 1], letter = typingWord[VSI + index]
                let hat = letter & (TONE_MASK | TONEW_MASK)
                return chrOf(letter) == chrOf(expected) && (hat == 0 || hat == expected & (TONE_MASK | TONEW_MASK))
            }
        }
    }

    // MARK: - Where the tone goes

    /// "oà, uý": on the vowel that is heard the most.
    private func handleModernMark() {
        let originalVEI = VEI, originalVowelCount = vowelCount
        var adjustedTrailing = false, preferLastRepeat = false
        if vowelCount >= 2 {
            let tailVowel = chr(VEI)
            var tailStart = VEI
            while tailStart > VSI && chr(tailStart - 1) == tailVowel { tailStart -= 1 }
            if VEI - tailStart + 1 >= 2 {
                let runHasDiacritic = typingWord[tailStart...VEI].contains { ($0 & (TONE_MASK | TONEW_MASK)) != 0 }
                if !runHasDiacritic && tailVowel == KEY_O && tailStart == VSI {
                    preferLastRepeat = true
                } else {
                    VEI = tailStart
                    vowelCount = (VSI...VEI).count { !isConsonant(chr($0)) }
                    adjustedTrailing = true
                }
            }
        }

        let first = chr(VSI), second = chr(VSI + 1), last = chr(VEI)
        VWSM = VEI

        // Three vowels take the tone in the middle: "ngoáo", "khuỷu", "nguều".
        // Only "uyê" takes it on the last one.
        if vowelCount == 3 && !(first == KEY_U && second == KEY_Y && chr(VSI + 2) == KEY_E) {
            VWSM = VSI + 1
        } else if vowelCount >= 2 && last == KEY_Y {
            if !(vowelCount == 2 && first == KEY_U && second == KEY_Y),
               let beforeY = (VSI...VEI).last(where: { chr($0) != KEY_Y }) { VWSM = beforeY }
        } else if second == KEY_I && [KEY_O, KEY_A, KEY_U].contains(first) {
            VWSM = VSI
        } else if VEI - 1 >= VSI && chr(VEI - 1) == KEY_A && last == KEY_Y {
            VWSM = VEI - 1
        } else if first == KEY_U && second == KEY_O {
            VWSM = VSI + 1
        } else if VSI + 1 <= VEI && (second == KEY_O || second == KEY_U) {
            VWSM = VEI - 1
        } else if first == KEY_O || first == KEY_U {
            VWSM = VEI
        }

        if VSI + 1 <= VEI {
            let letter = typingWord[VSI], next = typingWord[VSI + 1]
            let isUO = letter == (UInt32(KEY_U) | TONEW_MASK) && next == (UInt32(KEY_O) | TONEW_MASK)
            if (first == KEY_I || first == KEY_Y) && (next & (UInt32(KEY_E) | TONE_MASK)) != 0
                || first == KEY_U && next == (UInt32(KEY_O) | TONE_MASK) || isUO {
                let isDiphthong = next & TONE_MASK != 0
                    && ((first == KEY_I || first == KEY_Y) && second == KEY_E || first == KEY_U && second == KEY_O)
                    || letter & TONEW_MASK != 0 && next & TONEW_MASK != 0 && first == KEY_U && second == KEY_O
                let endsInSecond = VSI + 2 < idx
                    && [KEY_P, KEY_T, KEY_M, KEY_N, KEY_O, KEY_U, KEY_I, KEY_C].contains(chr(VSI + 2))
                VWSM = isDiphthong || endsInSecond ? VSI + 1 : VSI
            }
        }

        if vowelCount == 2 {
            if first == KEY_I && [KEY_A, KEY_U, KEY_O].contains(second) {
                // "già", "giò" but "mía", "dìu".
                VWSM = VSI == 0 || chr(VSI - 1) != KEY_G ? VSI : VSI + 1
            } else if first == KEY_U && second == KEY_A {
                if VSI > 0 && chr(VSI - 1) == KEY_Q {
                    VWSM = VSI + 1
                } else if VEI + 1 >= idx || !canHasEndConsonant() {
                    VWSM = VSI
                }
            } else if first == KEY_O && second == KEY_O {
                VWSM = VEI
            }
        }

        if preferLastRepeat { VWSM = originalVEI }
        if adjustedTrailing { VEI = originalVEI; vowelCount = originalVowelCount }
    }

    /// "òa, úy": on the first vowel when nothing follows them.
    private func handleOldMark() {
        let originalVEI = VEI, originalVowelCount = vowelCount
        if vowelCount >= 2 {
            let tailVowel = chr(VEI)
            var tailStart = VEI
            while tailStart > VSI && chr(tailStart - 1) == tailVowel { tailStart -= 1 }
            if VEI - tailStart + 1 >= 2 {
                VEI = tailStart
                vowelCount = (VSI...VEI).count { !isConsonant(chr($0)) }
            }
        }

        VWSM = vowelCount == 0 && chr(VEI) == KEY_I ? VEI : VSI
        if vowelCount == 3 || (VEI + 1 < idx && isConsonant(chr(VEI + 1)) && canHasEndConsonant()) { VWSM = VSI + 1 }
        // "ê" and "ơ" always have it.
        if let index = (VSI...VEI).first(where: {
            chr($0) == KEY_E && (typingWord[$0] & TONE_MASK) != 0 || chr($0) == KEY_O && (typingWord[$0] & TONEW_MASK) != 0
        }) { VWSM = index }

        VEI = originalVEI
        vowelCount = originalVowelCount
    }

    // MARK: - After every letter

    /// Moves the tone and completes "ươ" when the letters that follow ask for
    /// it: "hòa" and "n" are "hoàn", "nguơ" and "i" are "người".
    func checkGrammar(deltaBackSpace: Int) {
        guard idx > 1 && idx < ENGINE_MAX_BUFF else { return }
        findAndCalculateVowel(forGrammar: true)
        guard vowelCount > 0 else { return }
        var isCorrected = false
        let start = VSI

        if idx >= 3 {
            for i in (0..<idx).reversed() where [KEY_N, KEY_C, KEY_I, KEY_M, KEY_P, KEY_T].contains(chr(i)) {
                // "quới": the "u" belongs to "qu" and takes no hook.
                guard i >= 2 && chr(i - 1) == KEY_O && chr(i - 2) == KEY_U && chr(i - 3) != KEY_Q,
                      (typingWord[i - 1] ^ typingWord[i - 2]) & TONEW_MASK != 0 else { continue }
                typingWord[i - 2] |= TONEW_MASK
                typingWord[i - 1] |= TONEW_MASK
                isCorrected = true
                break
            }
        }

        if let i = (start...VEI).first(where: { (typingWord[$0] & MARK_MASK) != 0 }) {
            let staysForCycle = skipGrammarMarkNormalizationOnce && i < VEI
                && [KEY_A, KEY_E, KEY_O].contains(chr(VEI)) && (typingWord[VEI] & (TONE_MASK | TONEW_MASK)) != 0
            if !staysForCycle {
                if isHeldVowel(from: i) {
                    isCorrected = false
                } else {
                    let tone = typingWord[i] & MARK_MASK
                    typingWord[i] &= ~MARK_MASK
                    insertMark(tone, canModifyFlag: false)
                    if i != VWSM { isCorrected = true }
                }
            }
        }
        skipGrammarMarkNormalizationOnce = false

        if isCorrected {
            if hCode == HookCodeState.doNothing.rawValue { hCode = HookCodeState.willProcess.rawValue }
            report(from: start)
            hBPC += deltaBackSpace
            hExt = HookKeyKind.addedLetter.rawValue
        }
    }

    /// The vowel with the tone, or the one at the end, is held for effect:
    /// "nhéee". The tone stays where it is.
    private func isHeldVowel(from index: Int) -> Bool {
        var tailStart = VEI
        while tailStart > VSI && chr(tailStart - 1) == chr(VEI) { tailStart -= 1 }
        return tailStart < VEI && index <= tailStart || index < VEI && (index...VEI).allSatisfy { chr($0) == chr(index) }
    }

    // MARK: - Vowels held for effect

    /// Where the like vowels at the end of the word begin, when there are at
    /// least two of them after another letter.
    private var heldVowelStart: Int? {
        guard idx >= 3, !isConsonant(chr(idx - 1)) else { return nil }
        var start = idx - 1
        while start > 0 && chr(start - 1) == chr(idx - 1) { start -= 1 }
        return start > 0 && idx - start >= 2 ? start : nil
    }

    private func tryInsertMarkForElongatedTrailingVowel(_ data: UInt16) -> Bool {
        guard let tone = markMask(for: data), let start = heldVowelStart else { return false }

        if let index = (start..<idx).first(where: { (typingWord[$0] & MARK_MASK) != 0 }) {
            let isTakenBack = (typingWord[index] & tone) != 0
            for ii in start..<idx { typingWord[ii] &= ~MARK_MASK }
            if isTakenBack { tempDisableKey = true } else { typingWord[index] |= tone }
            hCode = isTakenBack ? HookCodeState.restore.rawValue : HookCodeState.willProcess.rawValue
            hExt = HookKeyKind.none.rawValue
            report(from: start)
            return true
        }
        guard !typingWord[..<start].contains(where: { ($0 & MARK_MASK) != 0 }) else { return false }

        // As if the vowel had been typed once.
        let before = (typingWord, idx, hCode, hExt, hBPC, hNCC, hData, tempDisableKey, vowelCount, VSI, VEI, VWSM)
        idx = start + 1
        insertMark(tone, canModifyFlag: false)
        guard typingWord[..<idx].contains(where: { ($0 & MARK_MASK) == tone }) else {
            (typingWord, idx, hCode, hExt, hBPC, hNCC, hData, tempDisableKey, vowelCount, VSI, VEI, VWSM) = before
            return false
        }
        idx = before.1
        tempDisableKey = before.7
        hCode = HookCodeState.willProcess.rawValue
        hExt = HookKeyKind.none.rawValue
        report(from: 0)
        return true
    }

    func canFixVowelWithDiacriticsForElongatedMark(_ data: UInt16) -> Bool {
        guard isMarkKey(data), let start = heldVowelStart,
              !typingWord[..<idx].contains(where: { ($0 & MARK_MASK) != 0 }) else { return false }
        let length = idx
        idx = start + 1
        defer { idx = length }
        return canFixVowelWithDiacriticsForMark()
    }

    func hasMarkedElongatedTrailingVowelForMark(_ data: UInt16) -> Bool {
        guard isMarkKey(data), let start = heldVowelStart else { return false }
        return typingWord[start..<idx].contains { ($0 & MARK_MASK) != 0 }
    }
}
