import XCTest
@testable import PHTV

/// English words typed in Vietnamese mode: they are on screen as typed from the
/// key that leaves nothing Vietnamese to make of them (issue #249), and
/// Vietnamese words are not touched.
final class ForeignWordTests: XCTestCase {
    private typealias Setup = TypingSimulator.Setup

    override func setUp() {
        super.setUp()
        TypingSimulator.loadDictionaries()
        Setup().apply()
    }

    override func tearDown() {
        PHTVEngineDataBridge.clearCustomDictionary()
        Setup().apply()
        super.tearDown()
    }

    private func type(_ text: String) -> String {
        do { return try TypingSimulator.type(TypingSimulator.keys(text)) } catch { return "\(error)" }
    }

    /// The screen after each key.
    private func screens(_ text: String) -> [String] {
        (1...text.count).map { type(String(text.prefix($0))) }
    }

    private func addToDictionary(english: [String] = [], vietnamese: [String] = []) {
        let entries = english.map { ["word": $0, "type": "en"] } + vietnamese.map { ["word": $0, "type": "vi"] }
        PHTVDictionaries.loadOwnWords(json: try! JSONSerialization.data(withJSONObject: entries))
    }

    // MARK: - English

    func testYesterdayIsNeverVietnamese() {
        let typed = (1...9).map { String("yesterday".prefix($0)) }
        for setup in [Setup(), Setup(modernTones: 0), Setup(inputType: 2), Setup(inputType: 3)] {
            setup.apply()
            XCTAssertEqual(screens("yesterday"), typed)
            XCTAssertEqual(type("yesterday "), "yesterday ")
        }
        // Here a Vietnamese word comes first until it is out of the question.
        Setup(restoreMode: .nonVietnamese, restoresWrongSpelling: 1).apply()
        XCTAssertEqual(Array(screens("yesterday")[5...]), Array(typed[5...]))
    }

    func testWordsShowAsTypedOnceTheyCannotBeVietnamese() {
        for (word, vietnameseUntil) in [
            ("tester", "tết"), ("visitor", "ví"), ("server", "sẻ"), ("window", "ưi"), ("what", "ư"), ("design", "dé"), ("card", "cả"),
            // The tone does not go with the ending: "tẽt", "cảc".
            ("text", "tẽ"), ("next", "nẽ"), ("target", "tả"), ("march", "mả"),
            // A key typed twice takes its mark back, but both belong to the word.
            ("office", "of"), ("session", "ses"), ("sorry", "sor"), ("class", "cla"),
            // Telex could go on with "ếp" and "fở", only nobody writes those.
            ("express", "ẽ"), ("forward", "fo"),
        ] {
            let screens = screens(word)
            let start = screens.lastIndex(of: vietnameseUntil) ?? 0
            XCTAssertEqual(Array(screens[(start + 1)...]), ((start + 2)...word.count).map { String(word.prefix($0)) }, word)
            for end in [" ", ",", ".", "/"] { XCTAssertEqual(type(word + end), word + end) }
        }
        XCTAssertEqual(type("Yesterday"), "Yesterday")
        XCTAssertEqual(type("WINDOW"), "WINDOW")
        Setup(capitalizesSentences: 1).apply()
        XCTAssertEqual(type("tester. visit"), "Tester. Visit")
    }

    /// One edit from "ưi" to "win", then plain letters.
    func testAForeignWordComesBackInOneEdit() {
        let engine = PHTVVietnameseEngine()
        engine.vKeyInit()
        engine.startNewSession()
        for key in [KEY_W, KEY_I, KEY_N] {
            engine.vKeyHandleEvent(event: .keyboard, state: .keyDown, data: key, capsStatus: 0, otherControlKey: false)
        }
        XCTAssertEqual(engine.hCode, HookCodeState.willProcess.rawValue)
        XCTAssertEqual([engine.hBPC, engine.hNCC], [2, 3])
        for key in [KEY_D, KEY_O, KEY_W, KEY_SPACE] {
            engine.vKeyHandleEvent(event: .keyboard, state: .keyDown, data: key, capsStatus: 0, otherControlKey: false)
            XCTAssertEqual(engine.hCode, HookCodeState.doNothing.rawValue)
        }
    }

    func testNamesAndTypingErrorsStayAsTyped() {
        for word in ["yesterdat", "postgres", "Winport", "webkit", "hardcode", "covid19", "text2"] {
            XCTAssertEqual(type(word + " "), word + " ")
        }
        XCTAssertEqual(type("yesterdat ⌫⌫y "), "yesterday ")
        XCTAssertEqual(type("yesterdat⌫y "), "yesterday ")
    }

    /// Letters typed twice on purpose, as before words were shown as typed.
    func testKeysTypedTwiceToGetPastTelex() {
        for (keys, word) in [
            ("worrd", "word"), ("Worrd", "Word"), ("harrd", "hard"), ("carreer", "career"), ("wwork", "work"), ("tesst", "test"),
            ("windoww", "window"), ("vissit", "visit"), ("visitt", "visit"),
        ] {
            XCTAssertEqual(type(keys + " "), word + " ", keys)
            XCTAssertEqual(type(keys + ","), word + ",", keys)
        }
    }

    func testWordsOfTheUsersOwnDictionaries() {
        XCTAssertEqual(type("phorg"), "phỏg", "not the beginning of any English word")
        addToDictionary(english: ["phorgi"])
        XCTAssertEqual(type("phorg"), "phorg")
        XCTAssertEqual(type("windo"), "windo")
        addToDictionary(vietnamese: ["window"])
        XCTAssertEqual(type("windo"), "ưindo", "the user calls it Vietnamese")
    }

    // MARK: - Vietnamese

    /// Every syllable, whatever the order of its keys, is composed all the way.
    func testNoVietnameseSyllableIsTakenForAForeignWord() {
        let shapes: [Character: (letter: String, mark: String)] = [
            "ă": ("a", "w"), "â": ("a", "a"), "ê": ("e", "e"), "ô": ("o", "o"), "ơ": ("o", "w"), "ư": ("u", "w"), "đ": ("d", "d"),
        ]
        for setup in [Setup(), Setup(spelling: 0)] {
            setup.apply()
            var taken: [String] = []
            for onset in PHTVVietnameseSyllable.onsets.union([""]).sorted() {
                for rime in PHTVVietnameseSyllable.rimes.sorted() where PHTVVietnameseSyllable.isPossible(onset + rime, tone: .acute) {
                    let isStopped = ["c", "p", "t", "ch"].contains { rime.hasSuffix($0) }
                    let letters = Array(onset + rime), lastVowel = letters.lastIndex { "aăâeêioôơuưy".contains($0) }!
                    for tone in isStopped ? ["s", "j"] : ["", "s", "f", "r", "x", "j"] {
                        func typed(_ letters: ArraySlice<Character>) -> String {
                            letters.map { shapes[$0].map { $0.letter + $0.mark } ?? String($0) }.joined()
                        }
                        var marks = ""
                        for letter in letters { if let mark = shapes[letter]?.mark, mark != "w" || !marks.contains("w") { marks += mark } }
                        let bare = letters.map { shapes[$0]?.letter ?? String($0) }.joined()
                        for keys in [typed(letters[...]) + tone, typed(letters[...lastVowel]) + tone + typed(letters[(lastVowel + 1)...]), bare + marks + tone] {
                            let engine = PHTVVietnameseEngine()
                            engine.vKeyInit()
                            engine.startNewSession()
                            for key in TypingSimulator.keys(keys) {
                                engine.vKeyHandleEvent(event: .keyboard, state: .keyDown, data: key.code, capsStatus: 0, otherControlKey: false)
                                if engine.autoEnglishSessionActive { taken.append(keys); break }
                            }
                        }
                    }
                }
            }
            XCTAssertTrue(taken.isEmpty, "\(taken.count): \(taken.prefix(20))")
        }
    }

    func testKeysThatEndAsAVietnameseWord() {
        for (keys, word) in [
            // Both begin like an English word: "yesterday", "forward".
            ("yeste", "yết"), ("forw", "fở"),
            // The tone comes before the hat.
            ("tieseng", "tiếng"), ("vieset", "viết"), ("bieren", "biển"),
            // The tone was wrong at first: "nẽt" looks like "next".
            ("nexts", "nét"), ("cartj", "cạt"),
            // "swow" is in the English dictionary.
            ("swowng", "sương"), ("swowngs", "sướng"), ("swowfn", "sườn"), ("swowir", "sưởi"),
            ("ddc", "đc"), ("ddt", "đt"), ("cer", "cẻ"),
        ] {
            XCTAssertEqual(type(keys + " "), word + " ", keys)
            XCTAssertEqual(type(keys + "."), word + ".", keys)
        }
        XCTAssertEqual(type("DDT "), "ĐT ")
        XCTAssertEqual(type("yeste⎋"), "yeste", "Esc asks for the keys")
        Setup(quickConsonants: 1).apply()
        XCTAssertEqual(type("ween "), "quên ")
        XCTAssertEqual(type("bas "), "bá ")
        XCTAssertEqual(type("basg "), "báng ")
    }

    /// A slip of the finger costs one Backspace, as if nothing had changed.
    func testBackspaceTakesBackTheKeyThatMadeAWordForeign() {
        for (keys, screen) in [
            ("card⌫", "cả"), ("card⌫m", "cảm"), ("cardm⌫⌫", "cả"), ("tieengs card⌫", "tiếng cả"), ("Card⌫", "Cả"),
            ("yester⌫", "yeste"), ("window⌫⌫⌫⌫", "ưi"), ("visitor⌫⌫⌫⌫", "ví"), ("visitor⌫⌫⌫⌫s", "vis"),
            // Words opened again after a space.
            ("cas ⌫d⌫", "cá"), ("wwork ⌫⌫⌫rk⌫", "wỏ"),
        ] {
            XCTAssertEqual(type(keys), screen, keys)
        }
    }

    // MARK: - Shortcuts

    func testShortcutsSeeTheWordAsItIsOnScreen() {
        Setup(macros: [("card", "thẻ"), ("of", "của"), ("f", "?"), ("đt", "điện thoại")].map { MacroItem(shortcut: $0, expansion: $1) }).apply()
        XCTAssertEqual(type("card "), "thẻ ")
        XCTAssertEqual(type("yesterday card."), "yesterday thẻ.")
        XCTAssertEqual(type("off "), "của ", "the second f takes the tone back")
        XCTAssertEqual(type("ddt "), "điện thoại ")
        // With shortcuts on, a word this long crashed the app.
        Setup(spelling: 0, macros: [MacroItem(shortcut: "x", expansion: "y")]).apply()
        let long = "inexswresponsibilitqcayesterdaycarreerexpress"
        XCTAssertEqual(type(long).count, long.count)
    }

    // MARK: - Parts

    func testWhatCanStillBecomeASyllable() {
        typealias Syllable = PHTVVietnameseSyllable
        for letters in ["", "t", "ngh", "q", "tie", "tiê", "uơ", "nguơi", "quyn", "đ", "đươ", "gi", "giê"] {
            XCTAssertTrue(Syllable.canBegin(with: letters, tone: .level), letters)
        }
        XCTAssertTrue(Syllable.canBegin(with: "cat", tone: .acute))
        XCTAssertFalse(Syllable.canBegin(with: "cat", tone: .hook))
        XCTAssertFalse(Syllable.canBegin(with: "gê", tone: .grave))
        for letters in ["yêtr", "ưin", "ưh", "vii", "card", "brâ", "fo"] {
            XCTAssertFalse(Syllable.canBegin(with: letters, tone: .level), letters)
            XCTAssertFalse(Syllable.canBegin(with: letters, tone: .level, spelledRight: false), letters)
        }
        XCTAssertTrue(Syllable.canBegin(with: "gê", tone: .grave, spelledRight: false), "a wrong spelling, not another language")
        XCTAssertTrue(Syllable.canBegin(with: "fo", tone: .hook, extraOnsets: ["f"]))
    }

    func testBeginningsOfEnglishWords() {
        var detector = PHTVWordDetector()
        detector.dictionaries = PHTVDictionaries.current
        func begins(_ letters: String) -> Bool { detector.beginsEnglish(TypingSimulator.keys(letters).map { UInt32($0.code) }) }
        for letters in ["y", "yeste", "yesterday", "win", "off", "postg"] { XCTAssertTrue(begins(letters), letters) }
        for letters in ["yett", "tieen", "dd", "nguw", "yesterdayx", "a1"] { XCTAssertFalse(begins(letters), letters) }
    }
}
