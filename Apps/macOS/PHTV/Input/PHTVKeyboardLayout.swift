//
//  PHTVKeyboardLayout.swift
//  PHTV
//
//  Finds the key of a US keyboard, which is what the engine knows, that writes
//  the same as a key of the keyboard in use.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import os

enum PHTVKeyboardLayout {
    // MARK: - On the thread of the event tap

    /// The key on a US keyboard, or the key itself as long as nobody knows.
    ///
    /// Only the main thread may ask macOS what a key writes: elsewhere that ends
    /// the app (issue #208). So keys are looked up in advance.
    static func usKeyCode(for event: CGEvent, fallback: UInt16) -> UInt16 {
        let known = PHTVCacheStateService.cachedLayoutConversion(UInt16(event.getIntegerValueField(.keyboardEventKeycode)))
        if known != unknown { return known }
        guard Thread.isMainThread else {
            prewarm()
            return fallback
        }
        return resolve(event, fallback: fallback)
    }

    /// Another keyboard is on.
    static func invalidate() {
        PHTVCacheStateService.invalidateLayoutCache()
        prewarm()
    }

    // MARK: - On the main thread

    private static let isPrewarmScheduled = OSAllocatedUnfairLock(initialState: false)

    /// Looks up every key.
    static func prewarm() {
        guard Thread.isMainThread else {
            // Many keys may come before the main thread has time.
            guard isPrewarmScheduled.withLock({ isScheduled in
                defer { isScheduled = true }
                return !isScheduled
            }) else { return }
            DispatchQueue.main.async {
                isPrewarmScheduled.withLock { $0 = false }
                prewarm()
            }
            return
        }
        guard let source = CGEventSource(stateID: .privateState) else { return }
        for code in 0..<UInt16(128) where PHTVCacheStateService.cachedLayoutConversion(code) == unknown {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: true) else { continue }
            event.flags = []
            _ = resolve(event, fallback: code)
        }
    }

    private static func resolve(_ event: CGEvent, fallback: UInt16) -> UInt16 {
        dispatchPrecondition(condition: .onQueue(.main))
        // Asking for the characters of a modifier raises an exception.
        guard let key = NSEvent(cgEvent: event), key.type == .keyDown || key.type == .keyUp else { return fallback }
        let base = key.charactersIgnoringModifiers ?? ""
        let code = usKey(writing: base) ?? key.characters.flatMap(usKey(writing:)) ?? azertyDigits[base] ?? fallback
        PHTVCacheStateService.setCachedLayoutConversion(
            UInt16(event.getIntegerValueField(.keyboardEventKeycode)), result: code)
        return code
    }

    // MARK: - Characters

    private static let unknown = UInt16.max

    private static func usKey(writing text: String) -> UInt16? { usKeys[text] ?? usKeys[text.lowercased()] }

    private static let usKeys: [String: UInt16] = [
        // Number row
        "`": 50, "~": 50, "1": 18, "!": 18, "2": 19, "@": 19, "3": 20, "#": 20, "4": 21, "$": 21,
        "5": 23, "%": 23, "6": 22, "^": 22, "7": 26, "&": 26, "8": 28, "*": 28, "9": 25, "(": 25,
        "0": 29, ")": 29, "-": 27, "_": 27, "=": 24, "+": 24,
        // First row (QWERTY)
        "q": 12, "w": 13, "e": 14, "r": 15, "t": 17, "y": 16, "u": 32, "i": 34, "o": 31, "p": 35,
        "[": 33, "{": 33, "]": 30, "}": 30, "\\": 42, "|": 42,
        // Second row (home row)
        "a": 0, "s": 1, "d": 2, "f": 3, "g": 5, "h": 4, "j": 38, "k": 40, "l": 37,
        ";": 41, ":": 41, "'": 39, "\"": 39,
        // Third row
        "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "n": 45, "m": 46,
        ",": 43, "<": 43, ".": 47, ">": 47, "/": 44, "?": 44,

        // International layout characters
        "ß": 27, "ü": 33, "ö": 41, "ä": 39, "é": 19, "è": 26, "ù": 39, "²": 50,
        "«": 30, "»": 42, "µ": 42, "ñ": 41, "¡": 24, "¿": 27, "¬": 50, "ò": 41,
        "ì": 24, "ç": 41, "º": 50, "ª": 50, "å": 33, "æ": 39, "ø": 41, "§": 50,
        "½": 50, "¤": 21, "ą": 0, "ć": 8, "ę": 14, "ł": 37, "ń": 45, "ó": 31, "ś": 1,
        "ź": 7, "ż": 6, "ě": 19, "š": 20, "č": 21, "ř": 23, "ž": 22, "ý": 26, "á": 28,
        "í": 25, "ú": 41, "ů": 33, "ď": 30, "ť": 39, "ň": 42, "ő": 27, "ű": 42,
        "ğ": 33, "ş": 41, "ı": 34, "´": 24, "¨": 33, "à": 29, "€": 14, "£": 20,
        "¥": 16, "¢": 8, "©": 8, "®": 15, "™": 17, "°": 28, "±": 24, "×": 7,
        "÷": 44, "≠": 24, "≤": 43, "≥": 47, "∞": 23, "…": 41, "–": 27, "—": 27,
        "‘": 39, "’": 39, "“": 39, "”": 39
    ]

    /// The digits of a French keyboard, which writes them with Shift.
    private static let azertyDigits: [String: UInt16] = [
        "&": 18, "é": 19, "\"": 20, "'": 21, "(": 23, "-": 22, "è": 26, "_": 28, "ç": 25, "à": 29,
    ]
}
