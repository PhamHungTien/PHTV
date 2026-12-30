//
//  PHTVVietnameseEngine+WordEnd.swift
//  PHTV
//
//  What a word becomes when a space or a sign ends it: a foreign word gets
//  back the keys that were typed.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

extension PHTVVietnameseEngine {
    /// - Parameters:
    ///   - handleCode: what to answer when the word changes.
    ///   - key: the key that ends the word. Esc asks for the keys as typed, so
    ///     it never makes a Vietnamese word.
    func finishWord(_ handleCode: Int32, endingWith key: UInt16) {
        hCode = HookCodeState.doNothing.rawValue
        if autoEnglishSessionActive {
            if key != KEY_ESC { finishWordShownAsTyped(handleCode) }
            return
        }
        // "bag" is "bang" for those who end words like that.
        if key == KEY_SPACE || isMacroBreakCode(key), !tempDisableKey, checkQuickConsonant() { return }
        if key != KEY_ESC, composeVietnameseAtLast(handleCode) { return }
        if settings.restoresEnglish, idx > 0 {
            if isSpellCheckingEnabled { checkSpelling(forceCheckVowel: true) }
            if restoreForeignWord(handleCode) { return }
        }
        if tempDisableKey, settings.restoreIfWrongSpelling != 0 { _ = restoreMisspelledWord(handleCode) }
    }

    // MARK: - Foreign words

    /// Gives a foreign word its keys back. False when the word stays.
    func restoreForeignWord(_ handleCode: Int32) -> Bool {
        guard let keys = keysOfForeignWord(), keys.count > 1, keys.count >= idx, keys.count <= stateIdx,
              // The word is on screen as typed: deleting and typing it again
              // would only flicker.
              keys != Array(typingWord.prefix(idx)) else { return false }
        hCode = handleCode
        hBPC = idx
        hNCC = keys.count
        hExt = HookKeyKind.restoredWord.rawValue
        typingWord.replaceSubrange(0..<keys.count, with: keys)
        if settings.capitalizesVietnamese && shouldUpperCaseEnglishRestore { typingWord[0] |= CAPS_MASK }
        shouldUpperCaseEnglishRestore = false
        for i in 0..<keys.count { hData[keys.count - 1 - i] = typingWord[i] }
        idx = keys.count
        return true
    }

    /// The keys of a word that means something in another language: all of
    /// them, or without one that was pressed twice to get past Telex. Nil for
    /// a word that stays as it is.
    func keysOfForeignWord() -> [UInt32]? {
        guard settings.restoresEnglish, idx > 0, keyStatesAreComplete, longWordHelper.isEmpty, !isUppercaseDAbbreviation() else { return nil }
        let keys = Array(keyStates.prefix(stateIdx))
        let letterCount = getEnglishLookupStateLength()
        let letters = Array(keys[..<letterCount]), digits = keys[letterCount...]
        guard letters.count > 1 else { return nil }
        // "text2" is a word too; "a1b2" is one only for those who keep
        // everything that is not Vietnamese.
        let isWord = letters.allSatisfy { isLetterKey(chrOf($0)) } && digits.allSatisfy { isNumberKey(chrOf($0)) }
        guard isWord || !settings.restoresOnlyEnglish && keys.allSatisfy({ isLetterKey(chrOf($0)) || isNumberKey(chrOf($0)) }) else { return nil }

        if isWord, prefersEnglishReading(letters, letterCount: idx - digits.count, englishOnly: settings.restoresOnlyEnglish) { return keys }
        guard !isVietnameseWord(letters) else { return nil }

        guard settings.restoresOnlyEnglish else {
            let stays = beginsWithExtraOnset(letters) || isEnglishAsShown
            return stays ? nil : keys
        }
        let isShownWithoutMarks = !hasVietnameseTransformsInTypingWord(idx)
        if detector.meansEnglish(letters)
            || detector.isEnglish(letters) && !detector.isVietnamese(letters) && !isVietnameseWordFromTypingWord(idx),
           !(idx == 1 && !isShownWithoutMarks), !isEnglishAsShown, !(isShownWithoutMarks && !digits.isEmpty) {
            return keys
        }
        guard !isVietnameseWordFromTypingWord(idx), !isShownWithoutMarks else { return nil }
        let once = keysWithoutRepeatedKey(letters) ?? keysWithoutRepeatedW(letters)
        return once.map { $0 + digits } ?? (isDoubleVowelWordInSimpleTelex(letters) ? keys : nil)
    }

    /// The keys, or the word they made, are in the Vietnamese dictionary.
    private func isVietnameseWord(_ keys: [UInt32]) -> Bool {
        // "for", "jar" and "zoo" are English even for those who write "f",
        // "j" or "z" in Vietnamese.
        let first = chrOf(keys[0])
        if first == KEY_Z || settings.quickStartConsonant == 0 && (first == KEY_F || first == KEY_J), detector.isEnglish(keys) { return false }
        if detector.isVietnamese(keys) { return true }
        // Without its marks "qưen" looks like "quen".
        return isVietnameseFromCanonicalTelex(idx) || !hasVietnameseTransformsInTypingWord(idx) && isVietnameseWordFromTypingWord(idx)
    }

    /// The word begins with one of the consonants the user added.
    private func beginsWithExtraOnset(_ keys: [UInt32]) -> Bool {
        PHTVCustomConsonants.matchesPrefix(keys.map(chrOf), rows: settings.customConsonantRows)
            || settings.quickStartConsonant != 0 && vnQuickStartConsonant[chrOf(keys[0])] != nil
    }

    private var isEnglishAsShown: Bool {
        !hasVietnameseTransformsInTypingWord(idx) && detector.isEnglish(typingWord.prefix(idx))
    }

    /// Preserve deliberate all-capital consonant abbreviations containing Đ.
    /// Vowel-bearing English words still follow the normal restore policy.
    private func isUppercaseDAbbreviation() -> Bool {
        var hasD = false
        for letter in typingWord.prefix(idx) {
            let key = chrOf(letter)
            guard (letter & CAPS_MASK) != 0, isConsonant(key), isLetterKey(key), (letter & (MARK_MASK | TONEW_MASK)) == 0 else { return false }
            if (letter & TONE_MASK) != 0 {
                guard key == KEY_D else { return false }
                hasD = true
            }
        }
        return hasD
    }

    // MARK: - English or Vietnamese

    /// The keys spell an English word, and what Telex made of them says that
    /// English was meant:
    /// - no Vietnamese syllable is written like that: "market" is "mảket",
    ///   "data" is "dât", "text" is "tẽt";
    /// - it is a syllable no word uses, while the English one is common: "door";
    /// - some keys left no trace: "cars" is "cá", "sorry" is "sory".
    private func prefersEnglishReading(_ keys: [UInt32], letterCount: Int, englishOnly: Bool) -> Bool {
        // VNI marks are digits, so its letters always stay as typed.
        guard !isVNI, letterCount > 1, letterCount <= typingWord.count else { return false }
        let word = Array(typingWord.prefix(letterCount))
        guard word != keys, detector.isEnglish(keys), !detector.isOwnVietnamese(keys) else { return false }
        let commonness = detector.englishCommonness(keys)

        guard hasVietnameseTransformsInTypingWord(letterCount) else {
            let shownCommonness = detector.englishCommonness(word)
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

    // MARK: - Keys pressed twice to get past Telex

    /// "carreer" and "worrd" were typed to get "career" and "word": the second
    /// "r" takes the tone of the first one back.
    private func keysWithoutRepeatedKey(_ keys: [UInt32]) -> [UInt32]? {
        // "beef" is a word as it is.
        guard !isVNI, keys.count >= 4, !detector.isEnglish(keys) else { return nil }
        // Not the first two: "dd" and "aa" are letters of their own.
        for index in 1..<(keys.count - 1) where chrOf(keys[index]) == chrOf(keys[index + 1]) {
            var once = keys
            once.remove(at: index)
            if detector.isEnglish(once) { return once }
        }
        return nil
    }

    /// "wwork" was typed to get "work": the first "w" alone is "ư".
    private func keysWithoutRepeatedW(_ keys: [UInt32]) -> [UInt32]? {
        guard !isVNI, keys.count > 2, chrOf(keys[0]) == KEY_W, chrOf(keys[1]) == KEY_W else { return nil }
        // The word may have grown by a letter the dictionary does not know.
        guard detector.isEnglish(keys[1...]) || keys.count > 3 && detector.isEnglish(keys[1...].dropLast()) else { return nil }
        var once = Array(keys[1...])
        if (typingWord[0] | keys[0]) & CAPS_MASK != 0 { once[0] |= CAPS_MASK }
        return once
    }

    /// Simple Telex leaves "career" and "seen" to the dictionary, for it has
    /// other habits than Telex with two vowels and a tone.
    func isDoubleVowelWordInSimpleTelex(_ keys: [UInt32]) -> Bool {
        guard isSimpleTelex, keys.count > 2 else { return false }
        return isDoubleVowelWord(keys[...]) || keys.count > 3 && isDoubleVowelWord(keys.dropLast())
    }

    private func isDoubleVowelWord(_ keys: ArraySlice<UInt32>) -> Bool {
        guard keys.count > 2, isMarkKey(chrOf(keys.last!)), hasAdjacentRepeatedVowelKeyStates(keys) else { return false }
        return !isDoubleVowelVietnamese(keys) && detector.isEnglish(keys)
    }

    /// A valid Vietnamese reading goes before an English one.
    private func isDoubleVowelVietnamese(_ keys: ArraySlice<UInt32>) -> Bool {
        let beforeTone = keys.dropLast()
        guard let doubled = zip(beforeTone, beforeTone.dropFirst()).first(where: { chrOf($0) == chrOf($1) && isVowel(chrOf($0)) }) else { return false }
        if detector.isVietnamese(keys) { return true }
        let first = keys.prefix(3).map(chrOf)
        switch chrOf(doubled.0) {
        case KEY_E: return first.starts(with: [KEY_G, KEY_H]) && keys.count >= 4 || first == [KEY_N, KEY_G, KEY_H] && keys.count >= 5
        case KEY_A: return keys.count <= 4
        case KEY_O: return hasVietnameseTransformsInTypingWord(idx) && (isVietnameseWordFromTypingWord(idx) || isVietnameseFromCanonicalTelex(idx))
        default: return false
        }
    }

    // MARK: - Misspelled words

    /// For those who keep nothing that is spelled wrong.
    func restoreMisspelledWord(_ handleCode: Int32) -> Bool {
        // Never delete more letters than the keys can bring back, not even
        // after a change of focus in the middle of a word.
        guard canRestoreRawKeys, typingWord[..<idx].contains(where: {
            !isConsonant(chrOf($0)) && $0 & (MARK_MASK | TONE_MASK | TONEW_MASK) != 0
        }) else { return false }
        hCode = handleCode
        hBPC = idx
        hNCC = stateIdx
        for i in 0..<stateIdx {
            typingWord[i] = keyStates[i]
            hData[stateIdx - 1 - i] = keyStates[i]
        }
        idx = stateIdx
        return true
    }
}
