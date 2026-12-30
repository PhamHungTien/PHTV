//
//  PHTVWordDetector.swift
//  PHTV
//
//  Tells English and Vietnamese words apart by the keys that were pressed.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// What the dictionaries say about the keys of a word. A key is a Mac key
/// code, with or without the flags the engine adds to it.
struct PHTVWordDetector {
    /// The settings that add to the consonants a Vietnamese word begins with.
    struct ExtraOnsets {
        /// The user's own: "z", "dz".
        var custom: [[UInt16]] = []
        /// "f", "j" and "w" typed for "ph", "gi" and "qu".
        var isQuick = false
    }

    var extraOnsets = ExtraOnsets()
    /// Those of the moment the key was pressed.
    var dictionaries = PHTVDictionaries.Content()

    // MARK: - Dictionaries

    func isEnglish(_ keys: some Collection<UInt32>) -> Bool {
        guard let word = Self.letters(of: keys) else { return false }
        return dictionaries.english?.contains(word) ?? false || contains(word, in: dictionaries.ownEnglishWords)
    }

    func isVietnamese(_ keys: some Collection<UInt32>) -> Bool {
        guard let word = Self.letters(of: keys) else { return false }
        return isInVietnameseDictionary(word) || contains(word, in: dictionaries.ownVietnameseWords)
    }

    /// The user added this word to their own Vietnamese words.
    func isOwnVietnamese(_ keys: some Collection<UInt32>) -> Bool {
        guard let word = Self.letters(of: keys) else { return false }
        return contains(word, in: dictionaries.ownVietnameseWords)
    }

    /// How common the English word is that these keys type, from 0 (rare, or
    /// no word at all) to 3.
    func englishCommonness(_ keys: some Collection<UInt32>) -> Int {
        Self.letters(of: keys).flatMap { dictionaries.english?.commonness(of: $0) } ?? 0
    }

    /// A common English word, or one the user added, begins with (or is)
    /// these keys.
    func beginsEnglish(_ keys: some Collection<UInt32>) -> Bool {
        guard let word = Self.letters(of: keys) else { return false }
        return dictionaries.english?.beginsCommonWord(word) ?? false || begins(word, in: dictionaries.ownEnglishWords)
    }

    /// One of the user's own Vietnamese words begins with (or is) these keys.
    func beginsOwnVietnamese(_ keys: some Collection<UInt32>) -> Bool {
        guard let word = Self.letters(of: keys) else { return false }
        return begins(word, in: dictionaries.ownVietnameseWords)
    }

    private func isInVietnameseDictionary(_ word: some Collection<UInt8>) -> Bool {
        dictionaries.vietnamese?.contains(word) ?? false
    }

    private func contains(_ word: [UInt8], in words: Set<String>) -> Bool {
        !words.isEmpty && words.contains(Self.text(word))
    }

    private func begins(_ word: [UInt8], in words: Set<String>) -> Bool {
        guard !words.isEmpty else { return false }
        let beginning = Self.text(word)
        return words.contains { $0.hasPrefix(beginning) }
    }

    // MARK: - English or Vietnamese

    /// Whether the keys mean the English word they spell. Vietnamese goes
    /// first: keys that type a Vietnamese word in Telex stay Vietnamese.
    func meansEnglish(_ keys: some Collection<UInt32>) -> Bool {
        guard let english = dictionaries.english, let letters = Self.letters(of: keys), letters.count >= 2 else { return false }
        let isEnglish = english.contains(letters)
        let allButLast = letters.dropLast()
        let endsInMark = isMark(letters.last!, after: letters[0])

        // "for", "jar" and "zoo" are English even for those who write "f",
        // "j" or "z" in Vietnamese.
        let prefersEnglish = isEnglish && beginsWithForeignLetter(letters)
        if !prefersEnglish {
            let withoutTones = Self.withoutTones(letters)
            guard !isInVietnameseDictionary(letters),
                  !(withoutTones.count >= 2 && isInVietnameseDictionary(withoutTones)),
                  !(endsInMark && isInVietnameseDictionary(allButLast)) else { return false }
        }

        if contains(letters, in: dictionaries.ownVietnameseWords) { return false }
        if contains(letters, in: dictionaries.ownEnglishWords) { return true }
        guard isEnglish else { return false }

        let mayBeCustom = hasCustomOnset(letters)
        if !mayBeCustom, beginsLikeNoVietnameseWord(letters) { return true }
        if endsInMark, mayBeCustom, isInVietnameseDictionary(allButLast) { return false }
        // "bawts" is on the way to "bắt".
        let mayBeVietnamese = mayBeCustom || !beginsLikeForeignKeys(letters) && beginsLikeVietnamese(letters)
        return !(mayBeVietnamese && endsLikeShortA(letters))
    }

    private static let a: UInt8 = 0, d: UInt8 = 3, f: UInt8 = 5, j: UInt8 = 9
    private static let q: UInt8 = 16, u: UInt8 = 20, w: UInt8 = 22, z: UInt8 = 25

    private static func letters(_ text: String) -> [UInt8] { text.utf8.map { $0 - 97 } }
    private static let vowels = Set(letters("aeiou"))
    private static let toneKeys = Set(letters("sfrxj"))
    private static let finals = Set(letters("ckmnpt"))
    /// Two consonants no Vietnamese word begins with.
    private static let foreignPairs = Set([
        "bl", "br", "cl", "cr", "dr", "fl", "fr", "gl", "gr", "kn", "pl", "pr",
        "sc", "sk", "sl", "sm", "sn", "sp", "st", "sw", "tw", "wr",
    ].map(letters))
    private static let foreignTriples = Set(["chr", "shr", "thr"].map(letters))

    private func hasCustomOnset(_ letters: [UInt8]) -> Bool {
        extraOnsets.custom.contains { onset in
            letters.count >= onset.count && zip(letters, onset).allSatisfy { $0 == Self.letter(UInt32($1)) }
        }
    }

    /// "f", "j" and "z", unless the first two are typed for "ph" and "gi".
    private func beginsWithForeignLetter(_ letters: [UInt8]) -> Bool {
        letters[0] == Self.z || !extraOnsets.isQuick && (letters[0] == Self.f || letters[0] == Self.j)
    }

    private func beginsLikeNoVietnameseWord(_ letters: [UInt8]) -> Bool {
        if letters[0] == Self.z || letters[0] == Self.f || letters[0] == Self.j { return beginsWithForeignLetter(letters) }
        let start = Array(letters.prefix(2))
        return Self.foreignPairs.contains(start) || start == Self.letters("sq")
            || letters.count > 2 && (start == Self.letters("ch") || Array(letters.prefix(3)) == Self.letters("shr"))
    }

    private func beginsLikeForeignKeys(_ letters: [UInt8]) -> Bool {
        if letters[0] == Self.z || letters[0] == Self.f || letters[0] == Self.j { return beginsWithForeignLetter(letters) }
        return letters.count > 2 && (Self.foreignPairs.contains(Array(letters.prefix(2))) || Self.foreignTriples.contains(Array(letters.prefix(3))))
    }

    private func beginsLikeVietnamese(_ letters: [UInt8]) -> Bool {
        switch letters[0] {
        case Self.z: false
        case Self.f, Self.j: extraOnsets.isQuick
        case Self.q: letters.count > 2 && letters[1] == Self.u
        default: true
        }
    }

    /// Whether the last key could be a tone, a hat, a hook or the bar of "đ".
    private func isMark(_ letter: UInt8, after first: UInt8) -> Bool {
        Self.marks.contains(letter) || letter == Self.d && first == Self.d
    }
    private static let marks = Set(letters("sfrxjwaoe"))

    /// An "ă" or its tone, and a consonant that ends a syllable: "bawts".
    private func endsLikeShortA(_ letters: [UInt8]) -> Bool {
        guard letters.count >= 4, letters.contains(where: Self.toneKeys.contains) else { return false }
        let hasShortA = letters.indices.dropLast().contains { index in
            letters[index] == Self.a && (letters[index + 1] == Self.w
                || index + 2 < letters.count && Self.toneKeys.contains(letters[index + 1]) && letters[index + 2] == Self.w)
        }
        guard hasShortA else { return false }
        let last = letters[letters.count - 1]
        return Self.finals.contains(last) || Self.toneKeys.contains(last) && Self.finals.contains(letters[letters.count - 2])
    }

    /// The letters without the tone or hook keys that follow a vowel.
    private static func withoutTones(_ letters: [UInt8]) -> [UInt8] {
        var kept: [UInt8] = [], index = 0
        while index < letters.count {
            kept.append(letters[index])
            let next = index + 1 < letters.count ? letters[index + 1] : nil
            index += vowels.contains(letters[index]) && next.map { toneKeys.contains($0) || $0 == w } == true ? 2 : 1
        }
        return kept
    }

    // MARK: - Keys and letters

    /// 0 (a) to 25 (z), or nil for a key that writes no letter.
    private static func letter(_ key: UInt32) -> UInt8? {
        let letter = letterOfKey[Int(key & 0x3F)]
        return letter < 26 ? letter : nil
    }

    private static let letterOfKey: [UInt8] = (0..<64).map { key in
        let character = EngineMacroKeyMap.character(for: UInt32(key))
        return (97...122).contains(character) ? UInt8(character - 97) : .max
    }

    /// The letters of a word, or nil when it is not all letters.
    private static func letters(of keys: some Collection<UInt32>) -> [UInt8]? {
        guard !keys.isEmpty, keys.count <= 30 else { return nil }
        var letters: [UInt8] = []
        letters.reserveCapacity(keys.count)
        for key in keys {
            guard let letter = letter(key) else { return nil }
            letters.append(letter)
        }
        return letters
    }

    private static func text(_ letters: [UInt8]) -> String {
        String(decoding: letters.map { $0 + 97 }, as: UTF8.self)
    }
}
