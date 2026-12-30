//
//  PHTVEngineDataBridge.swift
//  PHTV
//
//  Loads what the engine works with, and turns engine codes into text.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

enum PHTVEngineDataBridge {
    static func loadMacros(_ macros: [MacroItem]) {
        PHTVMacroLookup.load(macros, codeTable: PHTVEngineRuntimeFacade.currentCodeTable())
    }

    static func initializeEnglishDictionary(atPath path: String) -> Bool { PHTVDictionaries.loadEnglish(path: path) }
    static func initializeVietnameseDictionary(atPath path: String) -> Bool { PHTVDictionaries.loadVietnamese(path: path) }
    static func initializeCustomDictionary(withJSONData json: Data) { PHTVDictionaries.loadOwnWords(json: json) }
    static func clearCustomDictionary() { PHTVDictionaries.setOwnWords(english: [], vietnamese: []) }

    /// The text of engine codes in a code table, where one letter can be two
    /// characters.
    static func macroString(fromMacroData codes: [UInt32], codeTable: Int32) -> String {
        var text = ""
        for code in codes {
            if code & EngineBitMask.pureCharacter != 0 {
                if let scalar = UnicodeScalar(code & ~EngineBitMask.pureCharacter) { text.unicodeScalars.append(scalar) }
            } else if code & EngineBitMask.charCode == 0 {
                let character = EngineMacroKeyMap.character(for: code)
                if character != 0 { text += String(decoding: [character], as: UTF16.self) }
            } else {
                text += String(decoding: units(of: code, codeTable: codeTable), as: UTF16.self)
            }
        }
        return text
    }

    private static func units(of code: UInt32, codeTable: Int32) -> [UInt16] {
        let unit = UInt16(truncatingIfNeeded: code)
        switch codeTable {
        case Int32(CodeTable.unicode.toIndex()):
            return [unit]
        case Int32(CodeTable.unicodeComposite.toIndex()):
            // The three highest bits say which tone follows the letter.
            let tone = Int32(unit >> 13)
            return [unit & 0x1FFF] + (tone > 0 ? [EnginePackedData.unicodeCompoundMark(at: tone - 1)] : [])
        case Int32(CodeTable.tcvn.toIndex()), Int32(CodeTable.vniWindows.toIndex()), Int32(CodeTable.cp1258.toIndex()):
            let second = EnginePackedData.highByte(code)
            return [EnginePackedData.lowByte(code)] + (second > 32 ? [second] : [])
        default:
            return []
        }
    }
}
