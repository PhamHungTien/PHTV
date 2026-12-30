//
//  PHTVMacroLookup.swift
//  PHTV
//
//  Finds the text a shortcut stands for.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation
import os

/// The user's shortcuts and the Text Replacements of macOS, ready to be
/// compared with the letters of a word. Letters are engine codes: a key with
/// its Shift flag, or a character of the code table in use.
enum PHTVMacroLookup {
    struct Match {
        /// Empty for the clipboard, which the app puts in.
        let content: [UInt32]
        let type: SnippetType
        /// False for a shortcut that was typed in another case.
        let isExact: Bool
    }

    /// Replaces all shortcuts with these. Made ready for the code table in use
    /// first, so that no key has to wait for them.
    static func load(_ macros: [MacroItem], codeTable: Int32) {
        let shortcuts = Shortcuts(macros, codeTable: codeTable)
        state.withLock { $0 = State(macros: macros, byCodeTable: [codeTable: shortcuts]) }
    }

    /// The text for these letters. A date, a random word or a counter is made
    /// here, so ask once.
    static func match(for keys: [UInt32], autoCaps: Bool, codeTable: Int32) -> Match? {
        guard !keys.isEmpty else { return nil }
        let shortcuts = state.withLock { $0.shortcuts(for: codeTable) }

        func match(_ entry: Entry, isExact: Bool = false, _ change: (UInt32) -> UInt32 = { $0 }) -> Match {
            Match(content: entry.content(codeTable: codeTable).map(change), type: entry.type, isExact: isExact)
        }
        if let entry = shortcuts.entries[keys] { return match(entry, isExact: true) }

        guard let firstLetter = lowercased(keys[0], codeTable: codeTable) else {
            // Typed in lower case: a shortcut defined with capitals ("KTh")
            // still matches, and its text follows ("kth" is "kinh thánh").
            guard autoCaps, foldingCase(of: keys, codeTable: codeTable) == keys, let entry = shortcuts.foldedEntries[keys] else { return nil }
            return match(entry) { lowercasedText($0, codeTable: codeTable) }
        }

        var candidate = keys
        candidate[0] = firstLetter
        // "BTW" is all capitals, "Btw" is not.
        let isAllCaps = keys.count > 1 && lowercased(keys[1], codeTable: codeTable) != nil
        if isAllCaps { candidate = foldingCase(of: candidate, codeTable: codeTable) }

        // Text Replacements follow the case even when the user's own do not.
        guard let entry = shortcuts.entries[candidate] ?? (autoCaps ? shortcuts.foldedEntries[candidate] : nil),
              autoCaps || entry.type == .systemTextReplacement else { return nil }
        let plain = match(entry)
        let content = plain.content.enumerated().map { index, code in
            index == 0 || isAllCaps ? uppercasedText(code, codeTable: codeTable) : code
        }
        return Match(content: content, type: plain.type, isExact: false)
    }

    /// Whether a Text Replacement of macOS begins with these letters, in
    /// their own or in lower case.
    static func beginsTextReplacement(_ keys: [UInt32], codeTable: Int32) -> Bool {
        guard !keys.isEmpty else { return false }
        let beginnings = state.withLock { $0.shortcuts(for: codeTable).textReplacementBeginnings }
        guard !beginnings.isEmpty else { return false }
        return beginnings.contains(keys) || beginnings.contains(foldingCase(of: keys, codeTable: codeTable))
    }

    // MARK: - Loaded shortcuts

    private static let state = OSAllocatedUnfairLock(initialState: State())

    private struct State {
        var macros: [MacroItem] = []
        /// One set for each code table that was used: "đc" is other letters
        /// in TCVN3 than in Unicode (issue #146).
        var byCodeTable: [Int32: Shortcuts] = [:]

        mutating func shortcuts(for codeTable: Int32) -> Shortcuts {
            if let shortcuts = byCodeTable[codeTable] { return shortcuts }
            let shortcuts = Shortcuts(macros, codeTable: codeTable)
            byCodeTable[codeTable] = shortcuts
            return shortcuts
        }
    }

    private struct Entry {
        let type: SnippetType
        /// The text, or the format of a date, the words to choose from…
        let text: String
        let staticContent: [UInt32]

        func content(codeTable: Int32) -> [UInt32] {
            switch type {
            case .static: staticContent
            case .clipboard: []
            default: codes(of: EngineMacroSnippetRuntime.content(type, format: text), codeTable: codeTable)
            }
        }
    }

    private struct Shortcuts {
        let entries: [[UInt32]: Entry]
        /// Shortcuts defined with capitals ("KTh"), by their lower case, so
        /// "kth", "Kth" and "KTH" find them too. One defined in lower case
        /// goes first.
        let foldedEntries: [[UInt32]: Entry]
        /// Everything a Text Replacement of macOS looks like while it is typed.
        let textReplacementBeginnings: Set<[UInt32]>

        init(_ macros: [MacroItem], codeTable: Int32) {
            var entries: [[UInt32]: Entry] = [:]
            for macro in macros {
                let key = codes(of: macro.shortcut, codeTable: codeTable)
                guard !key.isEmpty else { continue }
                entries[key] = Entry(
                    type: macro.snippetType, text: macro.expansion,
                    staticContent: macro.snippetType == .static ? codes(of: macro.expansion, codeTable: codeTable) : [])
            }
            var folded: [[UInt32]: Entry] = [:]
            var beginnings: Set<[UInt32]> = []
            for (key, entry) in entries {
                if entry.type == .systemTextReplacement {
                    for length in 1...key.count { beginnings.insert(Array(key.prefix(length))) }
                }
                let lower = foldingCase(of: key, codeTable: codeTable)
                guard lower != key, entries[lower] == nil else { continue }
                // Of two spellings of one shortcut, always take the same.
                if let other = folded[lower], other.staticContent.lexicographicallyPrecedes(entry.staticContent) { continue }
                folded[lower] = entry
            }
            self.entries = entries
            foldedEntries = folded
            textReplacementBeginnings = beginnings
        }
    }

    // MARK: - Letters and engine codes

    /// A text as the engine writes it: letters on the keyboard as their keys,
    /// Vietnamese ones in the code table, everything else as it is.
    static func codes(of text: String, codeTable: Int32) -> [UInt32] {
        text.unicodeScalars.map { scalar in
            guard let character = UInt16(exactly: scalar.value) else { return scalar.value | EngineBitMask.pureCharacter }
            if let key = EngineMacroKeyMap.key(for: character) { return key }
            if let letter = EngineCodeTableLookup.findSourceKey(codeTable: 0, character: character),
               let code = EngineCodeTableLookup.characterForKey(codeTable: codeTable, keyCode: letter.keyCode, variantIndex: letter.variantIndex) {
                return UInt32(code) | EngineBitMask.charCode
            }
            return scalar.value | EngineBitMask.pureCharacter
        }
    }

    /// Nil for a letter that has no lower case, or is in it.
    private static func lowercased(_ code: UInt32, codeTable: Int32) -> UInt32? {
        if code & EngineBitMask.pureCharacter != 0 { return nil }
        if code & EngineBitMask.charCode == 0 {
            return code & EngineBitMask.caps == 0 ? nil : code & ~EngineBitMask.caps
        }
        return changingCase(of: code, toUpper: false, codeTable: codeTable)
    }

    private static func foldingCase(of key: [UInt32], codeTable: Int32) -> [UInt32] {
        key.map { lowercased($0, codeTable: codeTable) ?? $0 }
    }

    private static func lowercasedText(_ code: UInt32, codeTable: Int32) -> UInt32 {
        changingCase(ofKey: code, toUpper: false)
            ?? (code & EngineBitMask.charCode == 0 ? code : lowercased(code, codeTable: codeTable) ?? code)
    }

    private static func uppercasedText(_ code: UInt32, codeTable: Int32) -> UInt32 {
        changingCase(ofKey: code, toUpper: true)
            ?? (code & EngineBitMask.charCode == 0 ? code : changingCase(of: code, toUpper: true, codeTable: codeTable) ?? code)
    }

    /// The other case of a character on the keyboard.
    private static func changingCase(ofKey code: UInt32, toUpper: Bool) -> UInt32? {
        let character = EngineMacroKeyMap.character(for: code)
        guard character != 0, let scalar = UnicodeScalar(character) else { return nil }
        let text = toUpper ? String(scalar).uppercased() : String(scalar).lowercased()
        return EngineMacroKeyMap.key(for: text.utf16.count == 1 ? text.utf16.first! : character)
    }

    /// The other case of a letter in a code table, where capitals are at the
    /// even places. Nil when it is in that case already.
    private static func changingCase(of code: UInt32, toUpper: Bool, codeTable: Int32) -> UInt32? {
        guard let letter = EngineCodeTableLookup.findSourceKey(codeTable: codeTable, character: UInt16(truncatingIfNeeded: code)),
              (letter.variantIndex % 2 == 0) != toUpper,
              let other = EngineCodeTableLookup.characterForKey(
                  codeTable: codeTable, keyCode: letter.keyCode, variantIndex: letter.variantIndex + (toUpper ? -1 : 1)) else { return nil }
        return UInt32(other) | EngineBitMask.charCode
    }
}
