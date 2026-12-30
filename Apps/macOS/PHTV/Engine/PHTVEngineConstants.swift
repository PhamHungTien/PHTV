//
//  PHTVEngineConstants.swift
//  PHTV
//
//  Bit masks, packed output and key maps shared by the engine and its
//  callers. Foundation only, so the engine stays free of AppKit.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

enum EngineBitMask {
    static let caps: UInt32 = 0x0001_0000
    static let charCode: UInt32 = 0x0200_0000
    static let pureCharacter: UInt32 = 0x8000_0000
}

enum EnginePackedData {
    static let unicodeCompoundMarks: [UInt16] = [0x0301, 0x0300, 0x0309, 0x0303, 0x0323]

    static func lowByte(_ value: UInt32) -> UInt16 {
        UInt16(truncatingIfNeeded: value & 0x00FF)
    }

    static func highByte(_ value: UInt32) -> UInt16 {
        UInt16(truncatingIfNeeded: (value >> 8) & 0x00FF)
    }

    static func unicodeCompoundMark(at index: Int32) -> UInt16 {
        let safeIndex = Int(index)
        guard unicodeCompoundMarks.indices.contains(safeIndex) else {
            return 0
        }
        return unicodeCompoundMarks[safeIndex]
    }
}

/// `HookCodeState` for code that works with numbers.
enum EngineSignalCode {
    static let doNothing = HookCodeState.doNothing.rawValue
    static let willProcess = HookCodeState.willProcess.rawValue
    static let restore = HookCodeState.restore.rawValue
    static let replaceMacro = HookCodeState.replaceMacro.rawValue
    static let restoreAndStartNewSession = HookCodeState.restoreAndStartNewSession.rawValue
    static let maxBuffer = Int32(ENGINE_MAX_BUFF)
}

/// The characters of the keys of a US keyboard. The engine thinks in these
/// keys whatever layout is in use.
enum EngineMacroKeyMap {
    private static let rows: [(key: UInt16, characters: String)] = [
        (KEY_A, "aA"), (KEY_B, "bB"), (KEY_C, "cC"), (KEY_D, "dD"), (KEY_E, "eE"), (KEY_F, "fF"), (KEY_G, "gG"),
        (KEY_H, "hH"), (KEY_I, "iI"), (KEY_J, "jJ"), (KEY_K, "kK"), (KEY_L, "lL"), (KEY_M, "mM"), (KEY_N, "nN"),
        (KEY_O, "oO"), (KEY_P, "pP"), (KEY_Q, "qQ"), (KEY_R, "rR"), (KEY_S, "sS"), (KEY_T, "tT"), (KEY_U, "uU"),
        (KEY_V, "vV"), (KEY_W, "wW"), (KEY_X, "xX"), (KEY_Y, "yY"), (KEY_Z, "zZ"),
        (KEY_1, "1!"), (KEY_2, "2@"), (KEY_3, "3#"), (KEY_4, "4$"), (KEY_5, "5%"),
        (KEY_6, "6^"), (KEY_7, "7&"), (KEY_8, "8*"), (KEY_9, "9("), (KEY_0, "0)"),
        (KEY_BACKQUOTE, "`~"), (KEY_MINUS, "-_"), (KEY_EQUALS, "=+"), (KEY_LEFT_BRACKET, "[{"), (KEY_RIGHT_BRACKET, "]}"),
        (KEY_BACK_SLASH, "\\|"), (KEY_SEMICOLON, ";:"), (KEY_QUOTE, "'\""), (KEY_COMMA, ",<"), (KEY_DOT, ".>"), (KEY_SLASH, "/?"),
        (KEY_SPACE, " "),
    ]

    private static let unshifted = characters(at: 0), shifted = characters(at: 1)

    private static func characters(at index: Int) -> [UInt16] {
        var characters = [UInt16](repeating: 0, count: 256)
        for row in rows where row.characters.utf16.count > index { characters[Int(row.key)] = Array(row.characters.utf16)[index] }
        return characters
    }

    /// The character a key writes, with the Shift flag or without it. 0 for a
    /// key that writes none, and for anything that is not a plain key.
    static func character(for keyData: UInt32) -> UInt16 {
        switch keyData {
        case 0..<256: unshifted[Int(keyData)]
        case EngineBitMask.caps..<(EngineBitMask.caps + 256): shifted[Int(keyData - EngineBitMask.caps)]
        default: 0
        }
    }

    /// The key that writes a character, with the Shift flag if it needs Shift.
    static func key(for character: UInt16) -> UInt32? { keys[character] }

    private static let keys: [UInt16: UInt32] = {
        var keys: [UInt16: UInt32] = [:]
        for row in rows {
            for (index, character) in row.characters.utf16.enumerated() {
                keys[character] = UInt32(row.key) | (index == 1 ? EngineBitMask.caps : 0)
            }
        }
        return keys
    }()
}
