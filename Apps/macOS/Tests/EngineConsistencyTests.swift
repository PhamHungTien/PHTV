import XCTest
@testable import PHTV

/// Types into a pretend document the way the app does and checks that the
/// engine always knows what is on screen. When it does not, its next edit
/// deletes text it should leave alone.
final class EngineConsistencyTests: XCTestCase {
    private typealias Setup = TypingSimulator.Setup
    private typealias Key = TypingSimulator.Key

    private func type(_ text: String) -> String {
        do { return try TypingSimulator.type(TypingSimulator.keys(text)) } catch { return "\(error)" }
    }

    override func setUp() {
        super.setUp()
        TypingSimulator.loadDictionaries()
        Setup().apply()
    }

    override func tearDown() {
        Setup().apply()
        super.tearDown()
    }

    // MARK: - Any keys

    func testEngineAlwaysKnowsWhatIsOnScreen() {
        let macros = [("btw", "by the way"), ("đc", "được"), ("tt", "thông tin"), ("a.b", "x")]
            .map { MacroItem(shortcut: $0, expansion: $1) }
        let setups = [
            Setup(), Setup(name: "VNI", inputType: 1), Setup(name: "Simple Telex 1", inputType: 2),
            Setup(name: "Simple Telex 2", inputType: 3), Setup(name: "no spelling check", spelling: 0),
            Setup(name: "VNI, no spelling check", inputType: 1, spelling: 0),
            Setup(name: "old tones", modernTones: 0), Setup(name: "quick Telex", quickTelex: 1),
            Setup(name: "no English", restoresEnglish: 0), Setup(name: "quick consonants", quickConsonants: 1),
            Setup(name: "not Vietnamese", restoreMode: .nonVietnamese, restoresWrongSpelling: 1),
            Setup(name: "free marks", freeMarks: 1), Setup(name: "no custom consonants", customConsonants: 0),
            Setup(name: "capitals", capitalizesSentences: 1), Setup(name: "macros", macros: macros),
            Setup(name: "VNI, macros", inputType: 1, macros: macros),
            Setup(name: "quick Telex, macros, capitals", quickTelex: 1, capitalizesSentences: 1, macros: macros),
            Setup(name: "Caps Lock", capsLock: true), Setup(name: "VNI, Caps Lock", inputType: 1, capsLock: true),
            Setup(name: "Simple Telex, Caps Lock, macros", inputType: 2, macros: macros, capsLock: true),
        ]
        for setup in setups {
            setup.apply()
            var generator = TypingSimulator.Generator(state: 20_261_222)
            for _ in 0..<150 {
                let keys = TypingSimulator.randomKeys(vni: setup.inputType == 1, count: 24, using: &generator)
                do {
                    try TypingSimulator.type(keys, after: "xin ", capsLock: setup.capsLock)
                } catch {
                    return XCTFail("\(setup.name), typing \(TypingSimulator.name(of: keys)) \(error)")
                }
            }
        }
    }

    // MARK: - Vietnamese

    private static let tones: [(telex: String, vni: String, mark: String)] = [
        ("", "", ""), ("s", "1", "\u{301}"), ("f", "2", "\u{300}"), ("r", "3", "\u{309}"), ("x", "4", "\u{303}"), ("j", "5", "\u{323}"),
    ]
    private static let shapes: [Character: (letter: String, telex: String, vni: String)] = [
        "ă": ("a", "w", "8"), "â": ("a", "a", "6"), "ê": ("e", "e", "6"), "ô": ("o", "o", "6"),
        "ơ": ("o", "w", "7"), "ư": ("u", "w", "7"), "đ": ("d", "d", "9"),
    ]

    /// Where the tone of a rime is written.
    private static func toneIndex(_ rime: [Character], modern: Bool) -> Int {
        let vowels = rime.indices.filter { "aăâeêioôơuưy".contains(rime[$0]) }
        if let shaped = vowels.last(where: { "ăâêôơ".contains(rime[$0]) }) { return shaped }
        if let hooked = vowels.first(where: { rime[$0] == "ư" }) { return hooked }
        if vowels.count == 1 { return vowels[0] }
        if vowels.count == 3 || vowels.count < rime.count { return vowels[1] }
        return ["oa", "oe", "uy"].contains(String(rime)) && modern ? vowels[1] : vowels[0]
    }

    /// Every syllable, with its marks typed in place, at the end, and with the
    /// tone before the last consonant.
    func testEverySyllableCanBeTyped() {
        let unusual: Set<String> = ["ooc", "oong"] // typed with a third "o"
        for (setup, usesVNI) in [(Setup(restoresEnglish: 0), false), (Setup(modernTones: 0, restoresEnglish: 0), false),
                                 (Setup(inputType: 1, restoresEnglish: 0), true)] {
            setup.apply()
            var wrong: [String] = []
            // All initials once; the other settings change only the rimes.
            let onsets = setup.inputType == 0 && setup.modernTones != 0 ? PHTVVietnameseSyllable.onsets : ["đ", "h", "ng", "qu", "th"]
            for onset in onsets.union([""]).sorted() {
                for rime in PHTVVietnameseSyllable.rimes.subtracting(unusual).sorted() {
                    // "huow" is "hươ", as in other input methods; "ươu" needs
                    // both hooks after "th".
                    if rime == "uơ" && onset != "th" || rime == "ươu" && onset == "th" { continue }
                    if ["gi", "gh", "ngh", "k"].contains(onset) && !"iêe".contains(rime.first!) || onset == "gi" && "iy".contains(rime.first!) { continue }
                    if ["c", "g", "ng"].contains(onset) && "iêey".contains(rime.first!) { continue }
                    if onset == "qu" && "iouưô".contains(rime.first!) { continue }
                    let isStopped = rime.hasSuffix("c") || rime.hasSuffix("ch") || rime.hasSuffix("p") || rime.hasSuffix("t")
                    for tone in Self.tones where !isStopped || ["s", "j"].contains(tone.telex) {
                        let letters = Array(onset + rime), toneKey = usesVNI ? tone.vni : tone.telex
                        func typed(_ letter: Character) -> String {
                            Self.shapes[letter].map { $0.letter + (usesVNI ? $0.vni : $0.telex) } ?? String(letter)
                        }
                        let lastVowel = letters.lastIndex { "aăâeêioôơuưy".contains($0) }!
                        let inPlace = letters.map(typed).joined()
                        let toneFirst = letters[...lastVowel].map(typed).joined() + toneKey + letters[(lastVowel + 1)...].map(typed).joined()
                        var shapes: [String] = []
                        for letter in letters {
                            if let shape = Self.shapes[letter].map({ usesVNI ? $0.vni : $0.telex }), !(shapes.contains(shape) && ["w", "7"].contains(shape)) {
                                shapes.append(shape)
                            }
                        }
                        let atTheEnd = letters.map { Self.shapes[$0]?.letter ?? String($0) }.joined() + shapes.joined() + toneKey

                        var expected = Array(rime).map(String.init)
                        let index = Self.toneIndex(Array(rime), modern: setup.modernTones != 0)
                        expected[index] = (expected[index] + tone.mark).precomposedStringWithCanonicalMapping
                        let word = onset + expected.joined()
                        for keys in Set([inPlace + toneKey, toneFirst, atTheEnd]) where type(keys) != word {
                            wrong.append("\(keys) → \(type(keys)), not \(word)")
                        }
                    }
                }
            }
            XCTAssertTrue(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(20))")
        }
    }

    func testWordsThatUsedToComposeWrongly() {
        for (keys, word) in [
            ("Quowis", "Quới"), ("quown", "quơn"), ("ngoaos", "ngoáo"), ("huychj", "huỵch"), ("huychs", "huých"),
            ("diengsde", "điếng"), ("doatjd", "đoạt"), ("duomdwj", "đượm"), ("ngueeuf", "nguều"),
        ] {
            XCTAssertEqual(type(keys), word, keys)
        }
        // A tone typed before the hat, where the letters so far are English.
        for (keys, word) in [("huese", "huế"), ("muonso", "muốn"), ("biense", "biến"), ("hiemse", "hiếm"), ("dapsd", "đáp"), ("dapsdw", "đắp")] {
            XCTAssertEqual(type(keys + " "), word + " ", keys)
        }
        Setup(modernTones: 0).apply()
        XCTAssertEqual(type("huese"), "huế")
        XCTAssertEqual(type("hoaf"), "hòa")
    }

    func testQuickTelexNeedsADoubledConsonant() {
        Setup(quickTelex: 1).apply()
        for (keys, word) in [("ccaof", "chào"), ("nnuwowif", "người"), ("kkoong", "không"), ("ann", "ang"), ("coongj", "cộng"),
                             ("tieengs", "tiếng"), ("Ttaayf", "Thầy"), ("khacs", "khác")] {
            XCTAssertEqual(type(keys), word, keys)
        }
    }

    // MARK: - English

    func testCommonEnglishWordsComeBack() {
        let words = """
            text next market part data photo door keep meet root boot life left sort soft carlos iron desert \
            sorry offer pass miss less boss carry array persons posts roses horses surprising disaster virus \
            cars parts terms charts refer first were was for fix far with what teens maps guns pens lower tower
            """.split(whereSeparator: \.isWhitespace).map(String.init)
        for word in words {
            XCTAssertEqual(type(word + " "), word + " ")
            XCTAssertEqual(type(word + ","), word + ",")
        }
    }

    /// The same letters are a Vietnamese word, or the user undid a mark.
    func testVietnameseIsNotTakenForEnglish() {
        for (keys, word) in [
            ("hoom", "hôm"), ("homo", "hôm"), ("been", "bên"), ("thees", "thế"), ("cos", "có"), ("cas", "cá"), ("best", "bét"),
            ("off", "of"), ("ass", "as"), ("buss", "bus"), ("thiss", "this"), ("teet", "têt"), ("Lawks", "Lắk"), ("ddawks", "đắk"),
            ("chowf", "chờ"), ("chowj", "chợ"), ("chowi", "chơi"),
        ] {
            XCTAssertEqual(type(keys + " "), word + " ", keys)
        }
    }

    /// 3.7.20 deleted at most 15 letters, so the start of a longer word stayed.
    func testLongEnglishWordsComeBackWhole() {
        for word in ["internationalization", "responsibilities", "characteristically"] {
            XCTAssertEqual(type(word + " "), word + " ")
        }
    }

    // MARK: - Finished words

    func testEscapeLeavesAFinishedWordAlone() {
        XCTAssertEqual(type("chaof ⎋"), "chào ")
        XCTAssertEqual(type("chaof⎋"), "chaof")
        Setup(macros: [MacroItem(shortcut: "đc", expansion: "được")]).apply()
        XCTAssertEqual(type("ddc "), "được ")
        XCTAssertEqual(type("ddc⎋ "), "ddc ")
        XCTAssertEqual(type("ddc \\"), "được \\")
    }

    func testEscapeGivesTheKeysBackAsTheyWere() {
        for (keys, text) in [("DdA⎋", "DdA"), ("Vieetj⎋", "Vieetj"), ("nguwowiF⎋", "nguwowiF"), ("ph]⎋", "ph]")] {
            XCTAssertEqual(type(keys), text)
        }
        Setup(inputType: 1).apply()
        XCTAssertEqual(type("d9uocT6⎋"), "d9uocT6")
        Setup(capitalizesSentences: 1).apply()
        XCTAssertEqual(type("vieetj⎋"), "Vieetj")
        XCTAssertEqual(type("]⎋"), "]")
    }

    /// "A2" was "A@" and "OK." was "OK>".
    func testCapsLockLeavesSignsAndDigitsAlone() {
        func type(_ text: String) -> String {
            (try? TypingSimulator.type(TypingSimulator.keys(text), capsLock: true)) ?? "?"
        }
        for (keys, text) in [
            ("market2 ", "MARKET2 "), ("cars, ", "CARS, "), ("tieengs.", "TIẾNG."), ("covid19 ", "COVID19 "), ("[", "Ơ"), ("[[", "["),
            ("ph]", "PHƯ"), ("ph]⎋", "PH]"),
        ] {
            XCTAssertEqual(type(keys), text)
        }
        Setup(inputType: 1).apply()
        for (keys, text) in [("a66", "A6"), ("tie61ng", "TIẾNG"), ("[1]", "[1]")] {
            XCTAssertEqual(type(keys), text)
        }
    }

    func testABracketEndsAWordOfAnyLength() {
        for (keys, text) in [("ab[tieengs", "ab[tiếng"), ("xem[tieengs]", "xem[tiếng]"), ("[[tieengs]", "[tiếng]")] {
            XCTAssertEqual(type(keys), text)
        }
        Setup(inputType: 1).apply()
        XCTAssertEqual(type("ab[tie61ng"), "ab[tiếng")
        XCTAssertEqual(type("[tie61ng]"), "[tiếng]")
    }

    func testDigitsAfterAWordStay() {
        for word in ["work1", "career1", "word2", "covid19", "h2o"] { XCTAssertEqual(type(word + " "), word + " ") }
        XCTAssertEqual(type("wwork1 "), "work1 ")
    }

    // MARK: - Shortcuts

    /// The text was made twice, so a counter went 2, 4, 6 and a random word was
    /// cut to the length of another one.
    func testAShortcutMakesItsTextOnce() {
        let words = ["một", "hai mươi", "ba"]
        Setup(macros: [
            MacroItem(shortcut: "sttt", expansion: "HD-\(UUID().uuidString)-", snippetType: .counter),
            MacroItem(shortcut: "rrr", expansion: words.joined(separator: ","), snippetType: .random),
        ]).apply()
        for number in 1...12 { XCTAssertTrue(type("sttt ").hasSuffix("-\(number) "), "\(number)") }
        for _ in 0..<30 { XCTAssertTrue(words.contains(String(type("rrr ").dropLast()))) }
    }

    func testDeletingBackIntoAWordEditsThatWord() {
        XCTAssertEqual(type("toans hocj⌫⌫⌫⌫"), "toán")
        XCTAssertEqual(type("toan hoc⌫⌫⌫⌫s"), "toán")
        XCTAssertEqual(type("window xin⌫⌫⌫⌫s"), "windows")
        XCTAssertEqual(type("to ⌫os "), "tố ")
    }

    func testSentenceStartsWithACapitalAfterAnEnglishWord() {
        Setup(capitalizesSentences: 1).apply()
        XCTAssertEqual(type("market. xin"), "Market. Xin")
    }

    /// "qu" with a key that removes tones crashed the app.
    func testRemovingAToneThatIsNotThere() {
        XCTAssertEqual(type("quz"), "quz")
        XCTAssertEqual(type("qunz"), "qunz")
        Setup(inputType: 1).apply()
        XCTAssertEqual(type("qu0"), "qu0")
    }
}
