//
//  PHTVVietnameseEngine+Shortcuts.swift
//  PHTV
//
//  Shortcuts for a longer text, and quick consonants.
//
//  Made from the engine of OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

extension PHTVVietnameseEngine {
    // MARK: - Shortcuts

    /// What a shortcut is compared with: all that was typed since the last
    /// space, as it is on screen and as the keys were pressed ("\gets").
    func rebuildMacroKeys() {
        hMacroKey.removeAll()
        hMacroRawKey.removeAll()
        guard settings.usesMacros, spaceCount == 0 else { return }
        var earlier: [UInt32] = []
        for state in typingStates.reversed() {
            guard let first = state.first, chrOf(first) != KEY_SPACE else { break }
            earlier.insert(contentsOf: state, at: 0)
        }
        hMacroKey = earlier + longWordHelper + typingWord.prefix(idx) + specialChar
        hMacroRawKey = earlier + longWordHelper + keyStates.prefix(stateIdx) + specialChar
    }

    /// Puts the text of a shortcut in its place. False when there is none.
    func expandShortcut() -> Bool {
        guard settings.usesMacros, findMacro(hMacroKey) || hMacroRawKey != hMacroKey && findMacro(hMacroRawKey) else { return false }
        hCode = HookCodeState.replaceMacro.rawValue
        // Whichever of the two it was, this is what is on screen.
        hBPC = hMacroKey.count
        return true
    }

    private func findMacro(_ keys: [UInt32]) -> Bool {
        matchedMacro = PHTVMacroLookup.match(for: keys.map(get), autoCaps: settings.autoCapsMacro != 0, codeTable: settings.codeTable)
        hMacroData = matchedMacro?.content ?? []
        guard let matchedMacro else { return false }
        // Where the app expands Text Replacements itself, it does so for those
        // typed as they are defined. Doing it here too would write the text
        // twice.
        if settings.nativeSystemTextReplacementMode != 0, matchedMacro.type == .systemTextReplacement, matchedMacro.isExact {
            hMacroData = []
            macOSReplacesWord = true
            return false
        }
        return true
    }

    func mayBeTextReplacement(with data: UInt16, isCaps: Bool) -> Bool {
        let key = UInt32(data) | (isCaps ? CAPS_MASK : 0), codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        return PHTVMacroLookup.beginsTextReplacement(hMacroRawKey + [key], codeTable: codeTable)
            || PHTVMacroLookup.beginsTextReplacement(hMacroRawKey, codeTable: codeTable)
            || PHTVMacroLookup.beginsTextReplacement(hMacroKey.map(get), codeTable: codeTable)
    }

    /// While the typed word is still a prefix of a macOS Text Replacement
    /// shortcut in a native-replacement context, pass the physical key through
    /// unchanged so Telex (dd/aa/ow/...) cannot alter the shortcut before macOS
    /// sees its delimiter. The key is still recorded in the typing buffer, so
    /// the word composes normally once it stops matching a shortcut.
    func keepsNativeTextReplacementPrefixRaw(_ data: UInt16) -> Bool {
        let key = UInt32(data) | (isCaps ? CAPS_MASK : 0)
        guard settings.nativeSystemTextReplacementMode != 0, settings.usesMacros,
              PHTVMacroLookup.beginsTextReplacement(hMacroRawKey + [key], codeTable: settings.codeTable) else { return false }
        insertKey(data, isCaps)
        // The caller returns before its macro bookkeeping. Keep both macro
        // buffers in sync so the complete shortcut is still recognized when
        // its delimiter arrives.
        hMacroKey.append(key)
        hMacroRawKey.append(key)
        return true
    }

    // MARK: - Shortcuts in English

    /// In English nothing is composed, but shortcuts can still be expanded.
    func vEnglishMode(state: VKeyEventState, data: UInt16, isCaps: Bool, otherControlKey: Bool) {
        readSettings()
        hCode = HookCodeState.doNothing.rawValue
        var isFinished = true
        if !settings.usesMacros || state == .mouseDown || otherControlKey {
            // Whatever was typed before is not at the cursor any more.
        } else if data == KEY_SPACE || isMacroBreakCode(data) {
            _ = expandShortcut()
        } else if data == KEY_DELETE {
            if hMacroKey.isEmpty { willTempOffEngine = false }
            _ = hMacroKey.popLast()
            _ = hMacroRawKey.popLast()
            isFinished = false
        } else if !isBreakKey(data) || isSignKey(data) {
            if !willTempOffEngine {
                hMacroKey.append(UInt32(data) | (isCaps ? CAPS_MASK : 0))
                hMacroRawKey.append(UInt32(data) | (isCaps ? CAPS_MASK : 0))
            }
            isFinished = false
        }
        if isFinished {
            hMacroKey.removeAll()
            hMacroRawKey.removeAll()
            if settings.usesMacros { willTempOffEngine = false }
        }
    }

    // MARK: - Quick consonants

    /// Writes out consonants that were typed short: "f" is "ph" at the
    /// beginning of a word, "g" is "ng" at its end.
    func checkQuickConsonant() -> Bool {
        // Both consonants written out must still fit in the buffer.
        guard idx > 1, idx + 2 <= ENGINE_MAX_BUFF, longWordHelper.isEmpty else { return false }
        var word = Array(typingWord.prefix(idx))
        func written(_ consonants: [UInt16], _ caps: UInt32, _ secondCaps: UInt32) -> [UInt32] {
            [UInt32(consonants[0]) | caps & CAPS_MASK, UInt32(consonants[1]) | secondCaps & CAPS_MASK]
        }
        let start = settings.quickStartConsonant != 0 ? vnQuickStartConsonant[chrOf(word[0])] : nil
        if let start {
            // "Fong" is "Phong", "FONG" is "PHONG".
            word.replaceSubrange(..<1, with: written(start, word[0], word[0] & word[1]))
        }
        let last = word[word.count - 1]
        let end = settings.quickEndConsonant != 0 && !isConsonant(chrOf(word[word.count - 2])) ? vnQuickEndConsonant[chrOf(last)] : nil
        if let end { word.replaceSubrange((word.count - 1)..., with: written(end, last, last)) }
        guard start != nil || end != nil else { return false }

        hCode = HookCodeState.restore.rawValue
        hBPC = start != nil ? idx : 1
        hNCC = start != nil ? word.count : 2
        typingWord.replaceSubrange(0..<word.count, with: word)
        idx = word.count
        for (i, letter) in word.reversed().enumerated() { hData[i] = get(letter) }
        return true
    }

    /// Whether a space will write a quick consonant out.
    var endsAsQuickConsonant: Bool {
        guard idx > 1, !tempDisableKey else { return false }
        return settings.quickStartConsonant != 0 && vnQuickStartConsonant[chr(0)] != nil
            || settings.quickEndConsonant != 0 && !isConsonant(chr(idx - 2)) && vnQuickEndConsonant[chr(idx - 1)] != nil
    }
}
