//
//  PHTVConvertToolTextConversionService.swift
//  PHTV
//
//  Converts text between code tables, capitals and spellings.
//
//  Made from OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import Foundation

@objcMembers
final class PHTVConvertToolTextConversionService: NSObject {
    private struct Options {
        var toAllCaps: Bool
        var toAllNonCaps: Bool
        var toCapsFirstLetter: Bool
        var toCapsEachWord: Bool
        var removeMark: Bool
        var fromCode: Int32
        var toCode: Int32
    }

    private static let keyToAllCaps = "convertToolToAllCaps"
    private static let keyToAllNonCaps = "convertToolToAllNonCaps"
    private static let keyToCapsFirstLetter = "convertToolToCapsFirstLetter"
    private static let keyToCapsEachWord = "convertToolToCapsEachWord"
    private static let keyRemoveMark = "convertToolRemoveMark"
    private static let keyFromCode = UserDefaultsKey.convertToolFromCode
    private static let keyToCode = UserDefaultsKey.convertToolToCode

    private static let breakCodes: Set<UInt16> = [46, 63, 33] // . ? !
    private static let defaultCodeTable = Int32(CodeTable.unicode.toIndex())
    private static let minCodeTable = Int32(CodeTable.unicode.toIndex())
    private static let maxCodeTable = Int32(CodeTable.cp1258.toIndex())

    @objc(convertText:)
    class func convertText(_ text: String) -> String {
        convert(text)
    }

    class func quickConvertClipboard(
        fromCode: Int32,
        toCode: Int32,
        defaults: UserDefaults = .standard
    ) -> Bool {
        let originalFromCode = defaults.integer(forKey: keyFromCode)
        let originalToCode = defaults.integer(forKey: keyToCode)

        defer {
            defaults.set(originalFromCode, forKey: keyFromCode)
            defaults.set(originalToCode, forKey: keyToCode)
        }

        defaults.set(Int(sanitizeCodeTable(fromCode)), forKey: keyFromCode)
        defaults.set(Int(sanitizeCodeTable(toCode)), forKey: keyToCode)
        return PHTVManager.quickConvert()
    }

    class func convert(_ text: String, defaults: UserDefaults = .standard) -> String {
        convert(text, options: snapshotOptions(defaults: defaults))
    }

    /// The text as Unicode, with nothing else changed, whatever the stored choices are.
    class func unicode(_ text: String, fromCode: Int32) -> String {
        convert(text, options: Options(
            toAllCaps: false, toAllNonCaps: false, toCapsFirstLetter: false, toCapsEachWord: false,
            removeMark: false, fromCode: sanitizeCodeTable(fromCode), toCode: defaultCodeTable))
    }

    /// The formatted copy of a text: only what is between its tags is changed.
    class func convertHTML(_ html: String, defaults: UserDefaults = .standard) -> String {
        let options = snapshotOptions(defaults: defaults)
        let isForOldFonts = [CodeTable.tcvn, .vniWindows].contains { Int32($0.toIndex()) == options.toCode }
        let source = PHTVConvertToolHTML(html, replacesOldFonts: !isForOldFonts)
        return convert(source.text, parts: source.parts, options: options)
    }

    private class func convert(
        _ text: String, parts: [PHTVConvertToolHTML.Part]? = nil, options: Options
    ) -> String {
        guard !text.isEmpty else {
            return text
        }

        let source = Array(text.utf16)
        let capitals = sharedCodesForCapitals(in: source, parts: parts, codeTable: options.fromCode)
        var converted: [UInt16] = []
        converted.reserveCapacity(source.count + 4)

        var hasBreak = false
        var shouldUpperCase = options.toCapsFirstLetter || options.toCapsEachWord
        var index = 0

        /// Finds where the next capital belongs.
        func pass(_ character: UInt16) {
            if character == 10 || (hasBreak && character == 32) {
                if options.toCapsFirstLetter || options.toCapsEachWord {
                    shouldUpperCase = true
                }
            } else if character == 32 && options.toCapsEachWord {
                shouldUpperCase = true
            } else if breakCodes.contains(character) {
                hasBreak = true
            } else {
                shouldUpperCase = false
                hasBreak = false
            }
        }

        while index < source.count {
            if let part = parts?[index], part != .text {
                converted.append(source[index])
                switch part {
                case .symbol: pass(32)
                case .lineBreak: pass(10)
                case .tag, .text: break
                }
                index += 1
                continue
            }

            if index + 1 < source.count {
                var compoundCharacter = source[index]
                var consumedExtra = 0
                var hasCompoundCandidate = false

                switch options.fromCode {
                case Int32(CodeTable.vniWindows.toIndex()),
                     Int32(CodeTable.cp1258.toIndex()):
                    compoundCharacter = source[index] | (source[index + 1] << 8)
                    consumedExtra = 1
                    hasCompoundCandidate = true

                case Int32(CodeTable.unicodeComposite.toIndex()):
                    let mark = unicodeCompoundMarkIndex(for: source[index + 1])
                    if mark > 0 {
                        compoundCharacter = source[index] | mark
                        consumedExtra = 1
                        hasCompoundCandidate = true
                    }

                default:
                    break
                }

                if hasCompoundCandidate,
                   tryConvertCharacter(
                       compoundCharacter,
                       isCapital: capitals.contains(index),
                       options: options,
                       shouldUpperCase: shouldUpperCase,
                       output: &converted
                   ) {
                    index += consumedExtra + 1
                    shouldUpperCase = false
                    hasBreak = false
                    continue
                }
            }

            let singleCharacter = source[index]
            if tryConvertCharacter(
                singleCharacter,
                isCapital: capitals.contains(index),
                options: options,
                shouldUpperCase: shouldUpperCase,
                output: &converted
            ) {
                shouldUpperCase = false
                hasBreak = false
                index += 1
                continue
            }

            let forceUpperCase = options.toAllCaps || shouldUpperCase
            let forceLowerCase = options.toAllNonCaps || options.toCapsFirstLetter || options.toCapsEachWord

            if forceUpperCase {
                converted.append(uppercased(singleCharacter))
            } else if forceLowerCase {
                converted.append(lowercased(singleCharacter))
            } else {
                converted.append(singleCharacter)
            }

            pass(singleCharacter)
            index += 1
        }

        return String(decoding: converted, as: UTF16.self)
    }

    /// TCVN3 has one code for both cases of a letter with a tone; a font of its own drew the
    /// capitals. The letters around it tell which one it is: a word in capitals, or, for a word
    /// too short to tell ("Hà", "ở"), a whole line in capitals.
    private class func sharedCodesForCapitals(
        in source: [UInt16], parts: [PHTVConvertToolHTML.Part]?, codeTable: Int32
    ) -> Set<Int> {
        guard codeTable == Int32(CodeTable.tcvn.toIndex()) else { return [] }
        var found = Set<Int>()
        // The first letter of a word is often a capital and tells nothing.
        var word = (shared: [Int](), length: 0, hasCapitals: false, hasSmallLetters: false)
        var line = (undecided: [Int](), hasCapitals: false, hasSmallLetters: false)

        func endWord() {
            if word.hasSmallLetters {
                line.hasSmallLetters = true
            } else if word.hasCapitals {
                line.hasCapitals = true
                found.formUnion(word.shared)
            } else {
                line.undecided += word.shared
            }
            word = ([], 0, false, false)
        }
        func endLine() {
            endWord()
            if line.hasCapitals && !line.hasSmallLetters {
                found.formUnion(line.undecided)
            }
            line = ([], false, false)
        }

        for (index, character) in source.enumerated() {
            switch parts?[index] ?? .text {
            case .tag: continue
            case .symbol: endWord(); continue
            case .lineBreak: endLine(); continue
            case .text: break
            }
            switch character {
            case 10, 13:
                endLine()
                continue
            case 65...90:
                if word.length > 0 { word.hasCapitals = true }
            case 97...122:
                word.hasSmallLetters = true
            default:
                guard character > 127,
                      let (key, variant) = EngineCodeTableLookup.findSourceKey(codeTable: codeTable, character: character)
                else {
                    endWord()
                    continue
                }
                if isShared(character, key: key, variant: variant, codeTable: codeTable) {
                    word.shared.append(index)
                } else if variant % 2 != 0 {
                    word.hasSmallLetters = true
                } else if word.length > 0 {
                    word.hasCapitals = true
                }
            }
            word.length += 1
        }
        endLine()
        return found
    }

    /// Capitals come first in a code table, each followed by its small letter.
    private class func isShared(_ character: UInt16, key: UInt32, variant: Int32, codeTable: Int32) -> Bool {
        variant % 2 == 0 && EngineCodeTableLookup.characterForKey(
            codeTable: codeTable, keyCode: key, variantIndex: variant + 1) == character
    }

    private class func tryConvertCharacter(
        _ sourceCharacter: UInt16,
        isCapital: Bool,
        options: Options,
        shouldUpperCase: Bool,
        output: inout [UInt16]
    ) -> Bool {
        guard let (sourceKeyCode, sourceVariantIndex) = EngineCodeTableLookup.findSourceKey(
            codeTable: options.fromCode,
            character: sourceCharacter
        ) else {
            return false
        }

        var targetVariantIndex = sourceVariantIndex
        if !isCapital, isShared(
            sourceCharacter, key: sourceKeyCode, variant: sourceVariantIndex, codeTable: options.fromCode) {
            targetVariantIndex += 1
        }
        let forceUpperCase = options.toAllCaps || shouldUpperCase
        let forceLowerCase = options.toAllNonCaps || options.toCapsFirstLetter || options.toCapsEachWord
        let targetVariantCount = EngineCodeTableLookup.variantCount(
            codeTable: options.toCode,
            keyCode: sourceKeyCode
        )

        if forceUpperCase {
            targetVariantIndex -= targetVariantIndex % 2
        } else if forceLowerCase &&
                    (targetVariantIndex % 2 == 0) &&
                    (targetVariantIndex + 1) < targetVariantCount {
            targetVariantIndex += 1
        }

        guard var targetCharacter = EngineCodeTableLookup.characterForKey(
            codeTable: options.toCode,
            keyCode: sourceKeyCode,
            variantIndex: targetVariantIndex
        ) else {
            return false
        }

        if options.removeMark {
            let letter = EngineMacroKeyMap.character(for: UInt32(UInt8(truncatingIfNeeded: sourceKeyCode)))
            targetCharacter = targetVariantIndex % 2 == 0 ? uppercased(letter) : letter
        }

        appendTargetByCode(
            codeTable: options.toCode,
            targetCharacter: targetCharacter,
            output: &output
        )
        return true
    }

    private class func appendTargetByCode(
        codeTable: Int32,
        targetCharacter: UInt16,
        output: inout [UInt16]
    ) {
        switch codeTable {
        case Int32(CodeTable.unicode.toIndex()),
             Int32(CodeTable.tcvn.toIndex()):
            output.append(targetCharacter)

        case Int32(CodeTable.vniWindows.toIndex()),
             Int32(CodeTable.cp1258.toIndex()):
            let lowByte = targetCharacter & 0x00FF
            let highByte = (targetCharacter >> 8) & 0x00FF
            output.append(lowByte)
            if highByte > 32 {
                output.append(highByte)
            }

        case Int32(CodeTable.unicodeComposite.toIndex()):
            let markIndex = Int32(targetCharacter >> 13)
            if markIndex > 0 {
                output.append(targetCharacter & 0x1FFF)
                output.append(EnginePackedData.unicodeCompoundMark(at: markIndex - 1))
            } else {
                output.append(targetCharacter)
            }

        default:
            output.append(targetCharacter)
        }
    }

    private class func unicodeCompoundMarkIndex(for mark: UInt16) -> UInt16 {
        for index in 0..<5 {
            if mark == EnginePackedData.unicodeCompoundMark(at: Int32(index)) {
                return UInt16((index + 1) << 13)
            }
        }
        return 0
    }

    private class func uppercased(_ character: UInt16) -> UInt16 {
        transformCase(character, upper: true)
    }

    private class func lowercased(_ character: UInt16) -> UInt16 {
        transformCase(character, upper: false)
    }

    private class func transformCase(_ character: UInt16, upper: Bool) -> UInt16 {
        guard let scalar = UnicodeScalar(Int(character)) else {
            return character
        }
        let transformed = upper ? String(scalar).uppercased() : String(scalar).lowercased()
        guard transformed.utf16.count == 1, let value = transformed.utf16.first else {
            return character
        }
        return value
    }

    private class func snapshotOptions(defaults: UserDefaults) -> Options {
        var options = Options(
            toAllCaps: defaults.bool(forKey: keyToAllCaps),
            toAllNonCaps: defaults.bool(forKey: keyToAllNonCaps),
            toCapsFirstLetter: defaults.bool(forKey: keyToCapsFirstLetter),
            toCapsEachWord: defaults.bool(forKey: keyToCapsEachWord),
            removeMark: defaults.bool(forKey: keyRemoveMark),
            fromCode: sanitizeCodeTable(Int32(defaults.integer(forKey: keyFromCode))),
            toCode: sanitizeCodeTable(Int32(defaults.integer(forKey: keyToCode)))
        )

        if options.toAllCaps {
            options.toAllNonCaps = false
            options.toCapsFirstLetter = false
            options.toCapsEachWord = false
        } else if options.toAllNonCaps {
            options.toCapsFirstLetter = false
            options.toCapsEachWord = false
        }

        return options
    }

    private class func sanitizeCodeTable(_ codeTable: Int32) -> Int32 {
        guard codeTable >= minCodeTable, codeTable <= maxCodeTable else {
            return defaultCodeTable
        }
        return codeTable
    }
}
