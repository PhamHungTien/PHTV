//
//  PHTVVietnameseEngine+Spelling.swift
//  PHTV
//
//  Whether the letters make a Vietnamese syllable, or can still become one.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

extension PHTVVietnameseEngine {
    // MARK: - While typing

    /// Compares the letters with the tables of consonants and vowels, after
    /// every one of them. Keys for marks are letters in a word that is wrong.
    /// - Parameter forceCheckVowel: also look at which vowels go together,
    ///   which is not known before the word is complete.
    func checkSpelling(forceCheckVowel: Bool = false) {
        spellingOK = true; spellingVowelOK = true
        defer { tempDisableKey = !(spellingOK && spellingVowelOK) }
        guard idx > 0 else { return }
        var end = min(idx, ENGINE_MAX_BUFF)
        if chr(end - 1) == KEY_RIGHT_BRACKET { end -= 1 }
        guard end > 0 else { return }

        /// Letters that are not typed yet are not wrong.
        func isRow(_ row: [UInt16], at start: Int, isQuick: Bool) -> Bool {
            let ignored = isQuick ? END_CONSONANT_MASK : 0
            return row.indices.allSatisfy { start + $0 >= end || row[$0] & ~ignored == chr(start + $0) }
        }

        // The consonant at the beginning.
        var vowels = 0
        if isConsonant(chr(0)) {
            let isQuick = settings.quickStartConsonant != 0
            vowels = settings.consonantSpellingRows.first { $0.count <= end && isRow($0, at: 0, isQuick: isQuick) }?.count ?? end
        }
        spellingOK = vowels == end
        VSI = vowels
        guard vowels < end else { return }
        if vowels > 0 && vowels < end - 1 && chr(vowels) == KEY_U && chr(vowels - 1) == KEY_Q {
            vowels += 1
            VSI = vowels
        } else if end >= 3 && chr(0) == KEY_G && chr(1) == KEY_I && isConsonant(chr(2)) {
            vowels = 1
            VSI = 1
        }

        // Up to three vowels.
        var ending = vowels
        while ending < end, ending < vowels + 3, !isConsonant(chr(ending)) { ending += 1 }
        guard ending > vowels else { return }
        VEI = ending
        if ending - vowels > 1 && forceCheckVowel {
            spellingVowelOK = (vnVowelCombine[chr(vowels)] ?? []).contains { pattern in
                let last = vowels + pattern.count - 2
                return !(ending < end && pattern[0] == 0)
                    && !(last < end && isConsonant(chr(last)))
                    && pattern.indices.dropFirst().allSatisfy { index in
                        let letter = vowels + index - 1
                        return letter >= end || pattern[index] == typingWord[letter] & (CHAR_MASK | TONE_MASK | TONEW_MASK)
                    }
            }
        }

        // The consonants at the end.
        let isQuick = settings.quickEndConsonant != 0
        if vnEndConsonantTable.contains(where: { ending + $0.count >= end && isRow($0, at: ending, isQuick: isQuick) }) { spellingOK = true }
        guard spellingOK else { return }

        // "ch" and "t" go with sắc and nặng only.
        let endsInCH = idx >= 3 && chr(idx - 1) == KEY_H && chr(idx - 2) == KEY_C
        if endsInCH || idx >= 2 && chr(idx - 1) == KEY_T {
            let tone = typingWord[idx - (endsInCH ? 3 : 2)] & MARK_MASK
            spellingOK = tone & (MARK1_MASK | MARK5_MASK) != 0 || tone == 0
        }
    }

    // MARK: - The word as a syllable

    /// The word in lower case without its tone, and the tone.
    func spelled(_ word: some Sequence<UInt32>) -> (letters: String, tone: PHTVVietnameseSyllable.Tone) {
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

    enum VietnameseSpelling {
        case possible
        /// Right but for the tone its ending asks for: "dât", "môt".
        case lacksTone
        case impossible
    }

    func vietnameseSpelling(of word: [UInt32], customOnsets: Bool) -> VietnameseSpelling {
        let (letters, tone) = spelled(word), extraOnsets = customOnsets ? self.customOnsets : []
        if PHTVVietnameseSyllable.isPossible(letters, tone: tone, extraOnsets: extraOnsets) { return .possible }
        if tone == .level, PHTVVietnameseSyllable.isPossible(letters, tone: .acute, extraOnsets: extraOnsets) { return .lacksTone }
        // Names such as "Đắk Lắk" are in the dictionary although no rule allows them.
        return isVietnameseFromCanonicalTelex(word.count) ? .possible : .impossible
    }

    /// The initial consonants the user added: "fải", "zô".
    private var customOnsets: Set<String> {
        var onsets = Set(settings.customConsonantRows.map(lowercaseText))
        // A "w" typed first is an "ư", except in Simple Telex 1.
        if settings.inputType != VKeyInputType.simpleTelex1.rawValue { onsets.remove("w") }
        return onsets
    }

    /// Whether more keys can still make the word Vietnamese.
    /// - Parameter spelledRight: false to look at the letters alone. "gề" and
    ///   "cảt" are only misspelled, but no word begins with "yếtr".
    func canStillBeVietnamese(customOnsets allowsCustomOnsets: Bool, spelledRight: Bool = true) -> Bool {
        let (letters, tone) = spelled(typingWord.prefix(idx))
        let allowsQuickStart = settings.quickStartConsonant != 0
        var extraOnsets = allowsCustomOnsets ? customOnsets : []
        // The "w" of "wên" stayed a "w".
        if allowsCustomOnsets, chr(0) == KEY_W, settings.customConsonantRows.contains([KEY_W]) { extraOnsets.insert("w") }
        if allowsQuickStart { extraOnsets.formUnion(vnQuickStartConsonant.keys.map { lowercaseText([$0]) }) }

        var spellings = [letters]
        // A space will make "bag" "bang" and "wê" "quê".
        if settings.quickEndConsonant != 0, let ending = vnQuickEndConsonant[chr(idx - 1)] {
            spellings.append(letters.dropLast() + lowercaseText(ending))
        }
        if allowsQuickStart, chr(0) == KEY_U, (typingWord[0] & STANDALONE_MASK) != 0 {
            spellings += spellings.map { "w" + $0.dropFirst() }
        }
        return spellings.contains {
            PHTVVietnameseSyllable.canBegin(with: $0, tone: tone, extraOnsets: extraOnsets, spelledRight: spelledRight)
        } || isVietnameseFromCanonicalTelex(idx)
    }

    // MARK: - The word in the dictionary

    /// Compares the letters alone, without their marks.
    func isVietnameseWordFromTypingWord(_ length: Int) -> Bool {
        detector.isVietnamese(typingWord.prefix(min(length, 30)))
    }

    /// Compares the word in the spelling of the dictionary: every letter with
    /// its hat or hook, then the tone.
    func isVietnameseFromCanonicalTelex(_ length: Int) -> Bool {
        // The dictionary has "wowcs" for "ước", but this "w" stayed a "w".
        guard length > 0, chr(0) != KEY_W else { return false }
        var keys: [UInt32] = [], tone: UInt16?
        for letter in typingWord.prefix(length) {
            let key = chrOf(letter), hasHat = letter & TONE_MASK != 0
            keys.append(UInt32(key))
            if hasHat && (key == KEY_D || !isConsonant(key) && letter & STANDALONE_MASK == 0) { keys.append(UInt32(key)) }
            if letter & (TONEW_MASK | STANDALONE_MASK) != 0 { keys.append(UInt32(KEY_W)) }
            if let index = toneIndex(of: letter) { tone = PHTVTypingMethod.telex.tones[index] }
        }
        if let tone { keys.append(UInt32(tone)) }
        return keys.count >= 2 && !hasLetterThatReadsAsTone(length) && detector.isVietnamese(keys)
    }

    /// "êps" is written with the keys of "ếp", but it is not that word. The
    /// "r" of "tra" and "micrô" is only a letter.
    private func hasLetterThatReadsAsTone(_ length: Int) -> Bool {
        guard !isVNI else { return false }
        let word = Array(typingWord.prefix(length))
        return word.indices.contains { index in
            guard index > 0, let tone = markMask(for: chrOf(word[index])), !(index == 1 && chrOf(word[1]) == KEY_R) else { return false }
            var other = word
            other.remove(at: index)
            other[0] |= tone
            let (letters, spelledTone) = spelled(other)
            return PHTVVietnameseSyllable.isPossible(letters, tone: spelledTone)
        }
    }
}
