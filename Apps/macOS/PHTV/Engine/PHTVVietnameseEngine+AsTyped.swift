//
//  PHTVVietnameseEngine+AsTyped.swift
//  PHTV
//
//  Words that are on screen as they were typed while they are typed, because
//  they are not Vietnamese: "yesterday" is never "yếtrday" (issue #249).
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

extension PHTVVietnameseEngine {
    // MARK: - Which reading to show

    /// Runs after every letter; `alignOutput` then sends what changes on screen.
    func chooseReading(wordBeforeKey: TypedWord) {
        if autoEnglishSessionActive {
            guard let composedReading, keyStatesAreComplete, !showsKeysAsTyped(insteadOf: composedReading) else { return }
            typedWord = composedReading.typedWord
            stopShowingWordAsTyped()
        } else {
            guard showsForeignWordsAsTyped, settings.restoresEnglish, !isVNI, stateIdx > 1, canRestoreRawKeys,
                  showsKeysAsTyped(insteadOf: self) else { return }
            composedReading = composer(after: typedWord)
            wordBeforeForeignKey = wordBeforeKey
            // The first letter may have become a capital on its own.
            keyStates[0] |= typingWord[0] & CAPS_MASK
            typingWord.replaceSubrange(0..<stateIdx, with: keyStates.prefix(stateIdx))
            idx = stateIdx
            autoEnglishSessionActive = true
            beganInEnglish = detector.beginsEnglish(keyStates.prefix(stateIdx))
            hasQuickTelexExpansionInSession = false
            tookToneKeyAsLetter = false
        }
        // The edit is no longer a single letter added at the end.
        if hExt == HookKeyKind.addedLetter.rawValue { hExt = HookKeyKind.letter.rawValue }
    }

    /// Whether to show the keys instead of what Telex makes of them.
    /// "yếtr" can no longer become Vietnamese, and "yesterday" begins with
    /// "yester".
    private func showsKeysAsTyped(insteadOf reading: PHTVVietnameseEngine) -> Bool {
        let keys = Array(keyStates.prefix(stateIdx)), word = Array(reading.typingWord.prefix(reading.idx))
        let isMarked = reading.hasVietnameseTransformsInTypingWord(reading.idx)
        guard isMarked || word.map(chrOf) != keys.map(chrOf) else { return autoEnglishSessionActive }

        let isEnglish = detector.isEnglish(keys), beginsEnglish = detector.beginsEnglish(keys)
        guard autoEnglishSessionActive || isEnglish || beginsEnglish,
              !detector.beginsOwnVietnamese(keys),
              // "đt" and "đc" are short for Vietnamese words.
              word.contains(where: { isVowel(chrOf($0)) }) else { return false }

        if !isMarked, !reading.hasQuickTelexExpansionInSession {
            // A key typed twice took its mark back: "off" is "of", until more
            // letters show that both were meant, as in "office".
            return beginsEnglish && (autoEnglishSessionActive || !detector.beginsEnglish(word))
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
        return reading.keysOfForeignWord()?.count == keys.count
    }

    // MARK: - The other reading

    /// An engine that only composes: these keys, after this word if there is one.
    private func composer(
        after word: TypedWord? = nil, typing keys: some Sequence<UInt32> = [], takesToneKeysAsLetters: Bool = true
    ) -> PHTVVietnameseEngine {
        let engine = PHTVVietnameseEngine()
        engine.showsForeignWordsAsTyped = false
        engine.settings = settings
        engine.detector = detector
        engine.isSpellCheckingPaused = isSpellCheckingPaused
        engine.takesToneKeysAsLetters = takesToneKeysAsLetters
        if let word { engine.typedWord = word }
        keys.forEach(engine.type)
        return engine
    }

    func type(_ key: UInt32) {
        vKeyHandleEvent(event: .keyboard, state: .keyDown, data: chrOf(key),
                        capsStatus: (key & CAPS_MASK) != 0 ? 1 : 0, otherControlKey: false)
    }

    func stopShowingWordAsTyped() {
        autoEnglishSessionActive = false
        composedReading = nil
        wordBeforeForeignKey = nil
        beganInEnglish = false
    }

    // MARK: - Backspace

    /// Backspace in a word shown as typed takes back a key together with what
    /// it changed: without its "d", "card" is "cả" again.
    func takeBackLastKey() -> Bool {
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
        alignOutput(withShown: shown, key: KEY_DELETE)
        return true
    }

    // MARK: - The end of the word

    /// The word ends and is on screen as typed. That is what stays, unless the
    /// keys do make a word: "worrd" was typed to get "word", and "forw" is "fở"
    /// for those who write "f" for "ph".
    func finishWordShownAsTyped(_ handleCode: Int32) {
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
        if isSpellCheckingEnabled { checkSpelling(forceCheckVowel: true) }
        let handleCode = HookCodeState.restore.rawValue
        if !restoreForeignWord(handleCode), tempDisableKey, settings.restoreIfWrongSpelling != 0 { _ = restoreMisspelledWord(handleCode) }
        return Array(typingWord.prefix(idx))
    }

    // MARK: - A tone key that ends an English word

    /// "terms" keeps its "s": without a mark so far, the keys are an English
    /// word and no Vietnamese one.
    func shouldBypassSpecialKeyForEnglishWordConflict(_ data: UInt16) -> Bool {
        guard takesToneKeysAsLetters, settings.restoresEnglish, settings.restoresOnlyEnglish,
              isMarkKey(data) || !isVNI && data == KEY_W,
              !hasVietnameseTransformsInTypingWord(idx) else { return false }
        let keys = Array(keyStates.prefix(stateIdx))
        guard keys.count > 2, getEnglishLookupStateLength() == keys.count else { return false }
        return isDoubleVowelWordInSimpleTelex(keys)
            || detector.meansEnglish(keys) && detector.isEnglish(keys) && !detector.isVietnamese(keys)
    }

    /// "hues" is an English word, so its "s" was shown as a letter. The "e"
    /// of "huese" then says that Vietnamese was meant: compose the word after
    /// all. Returns false when the keys do not add up to a Vietnamese word.
    func composeVietnameseAfterAll(_ data: UInt16) -> Bool {
        guard tookToneKeyAsLetter, isKeyDouble(data) || isKeyW(data) || isKeyD(data),
              keyStatesAreComplete, longWordHelper.isEmpty else { return false }
        let keys = Array(keyStates.prefix(stateIdx))
        guard !detector.isEnglish(keys), !detector.beginsEnglish(keys) else { return false }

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
    func composeVietnameseAtLast(_ handleCode: Int32) -> Bool {
        guard tookToneKeyAsLetter, canRestoreRawKeys else { return false }
        let keys = Array(keyStates.prefix(stateIdx))
        guard !detector.isEnglish(keys) else { return false }
        let other = composer(typing: keys, takesToneKeysAsLetters: false)
        guard other.isVietnameseFromCanonicalTelex(other.idx) else { return false }
        replaceShownWord(with: Array(other.typingWord.prefix(other.idx)), handleCode)
        return true
    }
}
