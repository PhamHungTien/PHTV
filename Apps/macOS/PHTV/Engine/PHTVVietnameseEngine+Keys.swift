//
//  PHTVVietnameseEngine+Keys.swift
//  PHTV
//
//  What each key means in the typing method in use.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

/// The keys that make marks in one typing method.
final class PHTVTypingMethod: Sendable {
    /// Sắc, huyền, hỏi, ngã, nặng.
    let tones: [UInt16]
    /// Takes the tone away.
    let noTone: UInt16
    /// The hat of â, ê and ô.
    let hats: [UInt16]
    /// The hook of ơ and ư, and the breve of ă.
    let hooks: [UInt16]
    /// The bar of đ.
    let bar: UInt16
    /// Every key that can do more than write its letter.
    let special: [UInt16]

    private init(tones: [UInt16], noTone: UInt16, hats: [UInt16], hooks: [UInt16], bar: UInt16, alsoSpecial: [UInt16] = []) {
        (self.tones, self.noTone, self.hats, self.hooks, self.bar) = (tones, noTone, hats, hooks, bar)
        special = tones + [noTone] + hats + hooks + [bar] + alsoSpecial
    }

    /// "[" and "]" write "ơ" and "ư".
    static let telex = PHTVTypingMethod(
        tones: [KEY_S, KEY_F, KEY_R, KEY_X, KEY_J], noTone: KEY_Z, hats: [KEY_A, KEY_O, KEY_E], hooks: [KEY_W], bar: KEY_D,
        alsoSpecial: [KEY_LEFT_BRACKET, KEY_RIGHT_BRACKET])
    static let simpleTelex = PHTVTypingMethod(
        tones: telex.tones, noTone: KEY_Z, hats: telex.hats, hooks: telex.hooks, bar: KEY_D)
    static let vni = PHTVTypingMethod(
        tones: [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5], noTone: KEY_0, hats: [KEY_6], hooks: [KEY_7, KEY_8], bar: KEY_9)

    static func of(_ inputType: Int32) -> PHTVTypingMethod {
        switch VKeyInputType(rawValue: inputType) {
        case .vni: vni
        case .simpleTelex1, .simpleTelex2: simpleTelex
        case .telex, nil: telex
        }
    }
}

private let signKeys: Set<UInt16> = [
    KEY_BACKQUOTE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9,
    KEY_0, KEY_MINUS, KEY_EQUALS, KEY_LEFT_BRACKET, KEY_RIGHT_BRACKET, KEY_BACK_SLASH,
    KEY_SEMICOLON, KEY_QUOTE, KEY_COMMA, KEY_DOT, KEY_SLASH,
]

private let breakKeys: Set<UInt16> = [
    KEY_ESC, KEY_TAB, KEY_ENTER, KEY_RETURN, KEY_LEFT, KEY_RIGHT, KEY_DOWN, KEY_UP,
    KEY_COMMA, KEY_DOT, KEY_SLASH, KEY_SEMICOLON, KEY_QUOTE, KEY_BACK_SLASH,
    KEY_MINUS, KEY_EQUALS, KEY_BACKQUOTE,
]

private let shortcutBreakKeys: Set<UInt16> = [
    KEY_RETURN, KEY_COMMA, KEY_DOT, KEY_SLASH, KEY_SEMICOLON, KEY_QUOTE,
    KEY_BACK_SLASH, KEY_MINUS, KEY_EQUALS,
]

extension PHTVVietnameseEngine {
    var isVNI: Bool { settings.inputType == VKeyInputType.vni.rawValue }
    var isSimpleTelex: Bool { method === PHTVTypingMethod.simpleTelex }

    // MARK: - Marks

    /// A tone.
    func isMarkKey(_ key: UInt16) -> Bool { method.tones.contains(key) }

    func markMask(for key: UInt16) -> UInt32? {
        method.tones.firstIndex(of: key).map { MARK1_MASK << UInt32($0) }
    }

    func isKeyZ(_ key: UInt16) -> Bool { method.noTone == key }
    func isKeyDouble(_ key: UInt16) -> Bool { method.hats.contains(key) }
    func isKeyW(_ key: UInt16) -> Bool { method.hooks.contains(key) }
    func isKeyD(_ key: UInt16) -> Bool { method.bar == key }
    func isSpecialKey(_ key: UInt16) -> Bool { method.special.contains(key) }

    /// The second key of a doubled consonant: cc → ch, nn → ng…
    func isQuickTelexKey(_ key: UInt16) -> Bool {
        idx > 0 && chr(idx - 1) == key && vnQuickTelex[key] != nil
    }

    // MARK: - Ends of words

    /// Ends a word: a sign, Return, Tab, Esc, an arrow.
    func isBreakKey(_ key: UInt16) -> Bool { breakKeys.contains(key) }
    /// Ends a shortcut, and expands it.
    func isMacroBreakCode(_ key: UInt16) -> Bool { shortcutBreakKeys.contains(key) }
    /// Writes a sign or a digit.
    func isSignKey(_ key: UInt16) -> Bool { signKeys.contains(key) }
    func isBracketKey(_ key: UInt16) -> Bool { key == KEY_LEFT_BRACKET || key == KEY_RIGHT_BRACKET }

    // MARK: - What was pressed

    /// How many of the keys come before the signs and digits at the end.
    func getEnglishLookupStateLength() -> Int {
        (keyStates.prefix(stateIdx).lastIndex { isLetterKey(chrOf($0)) } ?? -1) + 1
    }

    func hasAdjacentRepeatedVowelKeyStates(_ keys: some Collection<UInt32>) -> Bool {
        zip(keys, keys.dropFirst()).contains { chrOf($0) == chrOf($1) && isVowel(chrOf($0)) }
    }
}
