import CoreGraphics
import XCTest
@testable import PHTV

/// Types into a pretend document, so that tests can compare what should be on
/// screen with what is.
enum TypingSimulator {
    /// The settings a test may change.
    struct Setup {
        var name = "Telex"
        var inputType: Int32 = 0
        var spelling: Int32 = 1
        var modernTones: Int32 = 1
        var quickTelex: Int32 = 0
        var restoresEnglish: Int32 = 1
        var restoreMode = AutoRestoreEnglishMode.englishOnly
        var restoresWrongSpelling: Int32 = 0
        var quickConsonants: Int32 = 0
        var freeMarks: Int32 = 0
        var customConsonants: Int32 = 1
        var capitalizesSentences: Int32 = 0
        var macros: [MacroItem] = []
        /// Not a setting of PHTV, but every key knows it.
        var capsLock = false

        func apply() {
            let facade = PHTVEngineRuntimeFacade.self
            facade.setCurrentLanguage(1)
            facade.setCurrentInputType(inputType)
            facade.setCurrentCodeTable(0)
            facade.setCheckSpelling(spelling)
            facade.setUseModernOrthography(modernTones)
            facade.setQuickTelex(quickTelex)
            facade.setAutoRestoreEnglishWord(restoresEnglish)
            facade.setAutoRestoreEnglishWordMode(Int32(restoreMode.rawValue))
            facade.setRestoreIfWrongSpelling(restoresWrongSpelling)
            facade.setQuickStartConsonant(quickConsonants)
            facade.setQuickEndConsonant(quickConsonants)
            facade.setFreeMark(freeMarks)
            facade.setAllowConsonantZFWJ(customConsonants)
            facade.setCustomConsonants(PHTVCustomConsonants.defaults)
            facade.setUpperCaseFirstChar(capitalizesSentences)
            facade.setUseMacro(macros.isEmpty ? 0 : 1)
            facade.setRestoreOnEscape(1)
            PHTVEngineDataBridge.loadMacros(macros)
        }
    }

    struct Key {
        let code: UInt16
        var isShifted = false
        /// What the event writes instead of the letter on the key.
        var text: String?
        /// Command, Option… held with it.
        var modifiers: CGEventFlags = []

        /// What the key writes. Caps Lock leaves signs and digits alone.
        func character(capsLock: Bool = false) -> UInt16 {
            EngineMacroKeyMap.character(
                for: UInt32(code) | (isShifted || capsLock && isLetterKey(code) ? EngineBitMask.caps : 0))
        }
    }

    enum Problem: Error, CustomStringConvertible {
        case deletesEarlierText(String)
        case losesTrack(String)

        var description: String {
            switch self {
            case .deletesEarlierText(let detail): "deletes text before the word: \(detail)"
            case .losesTrack(let detail): "does not know what is on screen: \(detail)"
            }
        }
    }

    static let codes: [Character: UInt16] = {
        var codes: [Character: UInt16] = ["⌫": KEY_DELETE, "⎋": KEY_ESC, " ": KEY_SPACE]
        for code in 0...KEY_BACKQUOTE where code != KEY_SPACE {
            let unit = EngineMacroKeyMap.character(for: UInt32(code))
            if unit != 0, let scalar = UnicodeScalar(unit) { codes[Character(scalar)] = code }
        }
        return codes
    }()

    static func keys(_ text: String) -> [Key] {
        text.map { character in
            let lower = Character(character.lowercased())
            return Key(code: codes[lower]!, isShifted: lower != character)
        }
    }

    static func text(_ codes: some Sequence<UInt32>) -> String {
        String(decoding: codes.map { code -> UInt16 in
            if code & EngineBitMask.pureCharacter != 0 { return UInt16(truncatingIfNeeded: code) }
            if code & EngineBitMask.charCode != 0 { return UInt16(truncatingIfNeeded: code) }
            return EngineMacroKeyMap.character(for: code)
        }, as: UTF16.self)
    }

    /// The document after these keys.
    @discardableResult
    static func type(_ keys: [Key], after existing: String = "", capsLock: Bool = false) throws -> String {
        let engine = PHTVVietnameseEngine()
        engine.vKeyInit()
        engine.startNewSession()
        engine.vPrimeUpperCaseFirstChar()
        var document = existing
        var lengthBeforeWord = existing.count
        for key in keys {
            engine.vKeyHandleEvent(event: .keyboard, state: .keyDown, data: key.code,
                                   capsStatus: key.isShifted ? 1 : capsLock ? 2 : 0, otherControlKey: false)
            let character = key.character(capsLock: capsLock)
            let typed = character == 0 ? "" : String(decoding: [character], as: UTF16.self)
            let code = engine.hCode
            if code == HookCodeState.doNothing.rawValue {
                if key.code == KEY_DELETE {
                    document = String(document.dropLast())
                    lengthBeforeWord = min(lengthBeforeWord, document.count)
                } else {
                    document += typed
                }
            } else {
                guard engine.hBPC <= document.count - lengthBeforeWord else {
                    throw Problem.deletesEarlierText("[\(document)] − \(engine.hBPC)")
                }
                document.removeLast(engine.hBPC)
                document += code == HookCodeState.replaceMacro.rawValue
                    ? text(engine.hMacroData.map(engine.getCharacterCode))
                    : text((0..<engine.hNCC).reversed().map { engine.hData[$0] })
                if code != HookCodeState.willProcess.rawValue { document += typed }
            }
            let known = knownText(engine)
            guard document.hasSuffix(known) else { throw Problem.losesTrack("[\(document)] ≠ [\(known)]".debugDescription) }
        }
        return document
    }

    /// What the engine thinks it has typed, earlier words included.
    private static func knownText(_ engine: PHTVVietnameseEngine) -> String {
        let finished = text(engine.typingStates.flatMap { $0 }.map(engine.getCharacterCode))
        return finished + String(repeating: " ", count: engine.spaceCount)
            + text(engine.shownWord()) + text(engine.specialChar.map(engine.getCharacterCode))
    }

    static func loadDictionaries() {
        PHTVEngineDataBridge.clearCustomDictionary()
        for (name, load) in [("en_dict", PHTVEngineDataBridge.initializeEnglishDictionary),
                             ("vi_dict", PHTVEngineDataBridge.initializeVietnameseDictionary)] {
            guard let path = Bundle.main.path(forResource: name, ofType: "bin") else { return XCTFail("Missing \(name).bin") }
            XCTAssertTrue(load(path), name)
        }
    }

    /// Readable form of the keys, for a failure message.
    static func name(of keys: [Key]) -> String {
        keys.map { key in
            let name = codes.first { $0.value == key.code }.map { String($0.key) } ?? "?"
            return key.isShifted ? name.uppercased() : name
        }.joined()
    }

    static let telexWords = ["tieengs", "vieetj", "nguwowif", "dduwowngf", "khoong", "hocj", "quyeenr", "giuwax", "huese",
                             "quown", "swowng", "yeste", "carf", "terminal", "address", "sorry", "yesterday", "window", "next",
                             "office", "worrd", "preferr", "forward", "btw", "ddc", "tt", "internationalization"]
    static let vniWords = ["tie61ng", "vie65t", "nguoi72", "d9u7o7ng2", "kho6ng", "hoc5", "quye6n3", "giu7a4", "20k", "a1b2",
                           "terminal", "btw", "d9c", "tt", "responsibilities"]

    /// Words, single letters, deletions, ESC and punctuation in any order.
    static func randomKeys(vni: Bool, count: Int, using generator: inout Generator) -> [Key] {
        var keys: [Key] = []
        while keys.count < count {
            switch Int.random(in: 0..<100, using: &generator) {
            case 0..<34:
                let word = (vni ? vniWords : telexWords).randomElement(using: &generator)!
                keys += Self.keys(Int.random(in: 0..<6, using: &generator) == 0 ? word.capitalized : word)
            case 34..<74:
                let letters = vni ? "aeiouydbcghnqt123456789" : "aeiouydbcghnqtsfrxjwz"
                keys += Self.keys(String(letters.randomElement(using: &generator)!))
            case 74..<86: keys += Self.keys(String(repeating: "⌫", count: Int.random(in: 1...4, using: &generator)))
            case 86..<93: keys += Self.keys(" ")
            case 93..<95: keys += Self.keys("⎋")
            default: keys += Self.keys(String(".,[]-/;'\\=`".randomElement(using: &generator)!))
            }
        }
        return keys
    }

    struct Generator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
