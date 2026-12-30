//
//  PHTVVietnameseEngine+Word.swift
//  PHTV
//
//  The letters of the word, the keys that made them, and the words before it.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

/// Hat, hook and tone, and an "ư" that was typed as a letter of its own.
private let anyMark = MARK_MASK | TONE_MASK | TONEW_MASK | STANDALONE_MASK

extension PHTVVietnameseEngine {
    // MARK: - Letters

    /// The key of a letter of the word, without capital or marks.
    func chr(_ index: Int) -> UInt16 {
        guard index >= 0 && index < typingWord.count else { return KEY_EMPTY }
        return chrOf(typingWord[index])
    }

    func setKeyData(_ index: Int, _ key: UInt16, _ isCaps: Bool) {
        guard index >= 0 && index < ENGINE_MAX_BUFF else { return }
        typingWord[index] = UInt32(key) | (isCaps ? CAPS_MASK : 0)
    }

    func insertKey(_ key: UInt16, _ isCaps: Bool, _ isCheckSpelling: Bool = true) {
        if idx >= ENGINE_MAX_BUFF {
            longWordHelper.append(typingWord.removeFirst())
            typingWord.append(0)
            setKeyData(ENGINE_MAX_BUFF - 1, key, isCaps)
        } else {
            setKeyData(idx, key, isCaps)
            idx += 1
        }
        if isSpellCheckingEnabled && isCheckSpelling { checkSpelling() }
        if key == KEY_D && idx - 2 >= 0 && isConsonant(chr(idx - 2)) {
            tempDisableKey = false
        }
    }

    func removeLastLetter() {
        idx -= 1
        guard !longWordHelper.isEmpty else { return }
        typingWord.removeLast()
        typingWord.insert(longWordHelper.removeLast(), at: 0)
        idx += 1
    }

    func hasVietnameseTransformsInTypingWord(_ length: Int) -> Bool {
        typingWord.prefix(max(0, length)).contains { $0 & anyMark != 0 }
    }

    // MARK: - Keys

    func insertState(_ key: UInt16, _ isCaps: Bool) {
        let state = UInt32(key) | (isCaps ? CAPS_MASK : 0)
        if stateIdx >= ENGINE_MAX_BUFF {
            keyStates.removeFirst()
            keyStates.append(state)
            keyStatesAreComplete = false
        } else {
            keyStates[stateIdx] = state
            stateIdx += 1
        }
    }

    /// The raw keys can only stand in for the word when they cover all of it.
    var canRestoreRawKeys: Bool {
        idx > 0 && idx <= stateIdx && stateIdx <= keyStates.count && keyStatesAreComplete && longWordHelper.isEmpty
    }

    /// The keys that type the word as it stands: every letter with its hat or
    /// hook, then the tone. After a letter is deleted, or an earlier word is
    /// picked up again, the keys really typed no longer match the text, and
    /// restoring them would bring back letters the user took out.
    func rebuildKeyStates() {
        stateIdx = 0
        keyStatesAreComplete = true
        let word = typingWord.prefix(idx)
        let allCaps = word.count > 1 && word.allSatisfy { ($0 & CAPS_MASK) != 0 }
        let isMarkCaps = allCaps && !isVNI
        var toneKey: UInt16?
        for value in word {
            let key = chrOf(value)
            let isCaps = (value & CAPS_MASK) != 0
            if (value & STANDALONE_MASK) != 0 && key == KEY_U && !isVNI {
                insertState(KEY_W, isCaps)
            } else {
                insertState(key, isCaps)
                if (value & TONE_MASK) != 0 {
                    insertState(isVNI ? (key == KEY_D ? KEY_9 : KEY_6) : key, isMarkCaps)
                } else if (value & TONEW_MASK) != 0 {
                    insertState(isVNI ? (key == KEY_A ? KEY_8 : KEY_7) : KEY_W, isMarkCaps)
                }
            }
            if let index = toneIndex(of: value) { toneKey = method.tones[index] }
        }
        if let toneKey { insertState(toneKey, isMarkCaps) }
    }

    /// Puts the keys in the place of the word: Esc asks for them.
    func restoreToRawKeys() -> Bool {
        guard canRestoreRawKeys, hasVietnameseTransformsInTypingWord(idx) else { return false }
        var keys = Array(keyStates.prefix(stateIdx))
        // A first letter that became a capital on its own stays one.
        if isLetterKey(chrOf(keys[0])) { keys[0] |= typingWord[0] & CAPS_MASK }
        hCode = HookCodeState.restore.rawValue
        hBPC = idx; hNCC = keys.count
        typingWord.replaceSubrange(0..<keys.count, with: keys)
        for (i, key) in keys.reversed().enumerated() { hData[i] = key }
        idx = keys.count
        rebuildMacroKeys()
        return true
    }

    // MARK: - Words before this one

    func saveWord() {
        if hCode == HookCodeState.replaceMacro.rawValue {
            save(hMacroData)
        } else if idx > 0 {
            if !longWordHelper.isEmpty {
                save(longWordHelper)
                longWordHelper.removeAll()
            }
            save(typingWord.prefix(idx))
        }
    }

    func saveWord(_ key: UInt32, _ count: Int) {
        typingStates.append([UInt32](repeating: key, count: count))
    }

    func saveSpecialChar() {
        typingStates.append(specialChar)
        specialChar.removeAll()
    }

    /// In pieces that fit into the word when Backspace opens them again.
    private func save(_ letters: some Collection<UInt32>) {
        var rest = letters[...]
        repeat {
            typingStates.append(Array(rest.prefix(ENGINE_MAX_BUFF)))
            rest = rest.dropFirst(ENGINE_MAX_BUFF)
        } while !rest.isEmpty
    }

    /// Backspace reached the end of what was typed before.
    func restoreLastTypingState() {
        guard let last = typingStates.popLast(), !last.isEmpty else { return }
        // Look at every character: a word can begin with a sign ("]giữa"),
        // and so can the text of a shortcut.
        if last.allSatisfy({ $0 == UInt32(KEY_SPACE) }) {
            spaceCount = last.count
            idx = 0
        } else if last.allSatisfy({ $0 & ~(CAPS_MASK | CHAR_MASK) == 0 && isSignKey(chrOf($0)) }) {
            idx = 0
            specialChar = last
            checkSpelling()
        } else {
            typingWord.replaceSubrange(0..<last.count, with: last)
            idx = last.count
            rebuildKeyStates()
            if isSpellCheckingEnabled { checkSpelling() } else { tempDisableKey = false }
        }
    }

    // MARK: - Letters on screen

    /// A letter in the code table in use, or the letter as it is when the
    /// table has nothing of its own for it.
    func getCharacterCode(_ data: UInt32) -> UInt32 {
        guard vnCodeTable.indices.contains(Int(settings.codeTable)) else { return data }
        let hat = data & (data & TONE_MASK != 0 ? TONE_MASK : TONEW_MASK)
        let small = data & CAPS_MASK != 0 ? 0 : 1

        // With a tone the letter has a row of its own, and a pair for each
        // tone. Without one its hat and its hook are the first two pairs of
        // the plain letter.
        let row: UInt32, column: Int
        if let tone = toneIndex(of: data) {
            let hasHatPairs = hat == 0 && [KEY_A, KEY_O, KEY_U, KEY_E].contains(chrOf(data))
            (row, column) = (data & CHAR_MASK | hat, (tone + (hasHatPairs ? 2 : 0)) * 2 + small)
        } else {
            guard hat != 0 else { return data }
            (row, column) = (data & CHAR_MASK, (hat == TONE_MASK ? 0 : 2) + small)
        }
        guard let codes = vnCodeTable[Int(settings.codeTable)][row], column < codes.count else { return data }
        return UInt32(codes[column]) | CHAR_CODE_MASK
    }

    func get(_ data: UInt32) -> UInt32 { getCharacterCode(data) }

    // MARK: - Another word in its place

    /// The word being typed and the keys that made it.
    struct TypedWord {
        let letters: [UInt32], length: Int
        let keys: [UInt32], keyCount: Int
        let takesNoMarks: Bool, tookToneKeyAsLetter: Bool, hasQuickTelexExpansion: Bool
    }

    var typedWord: TypedWord {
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

    /// Puts another word in the place of the one on screen. The key that ended
    /// the word follows it.
    func replaceShownWord(with word: [UInt32], _ handleCode: Int32) {
        let shown = shownWord()
        typingWord.replaceSubrange(0..<word.count, with: word)
        idx = word.count
        let wanted = shownWord()
        guard shown != wanted else {
            hCode = HookCodeState.doNothing.rawValue
            return
        }
        let kept = zip(shown, wanted).prefix { $0 == $1 }.count
        hCode = handleCode; hExt = HookKeyKind.restoredWord.rawValue
        hBPC = shown.count - kept
        hNCC = wanted.count - kept
        for (i, code) in wanted[kept...].reversed().enumerated() { hData[i] = code }
    }
}
