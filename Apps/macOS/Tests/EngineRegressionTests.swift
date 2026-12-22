// EngineRegressionTests.swift
// PHEngineTests
//
// Engine regression coverage using XCTest
// Created by Phạm Hùng Tiến on 2026.
// Copyright © 2026 Phạm Hùng Tiến. All rights reserved.

import XCTest
@testable import PHTV

final class EngineRegressionTests: XCTestCase {
    // MARK: - Constants

    private let eventKeyboard: Int32 = 0  // PHTV_ENGINE_EVENT_KEYBOARD
    private let stateKeyDown: Int32  = 0  // PHTV_ENGINE_EVENT_STATE_KEY_DOWN

    // MARK: - Suite setup / teardown

    // Dictionaries are already loaded by PHTV.app at launch (applicationDidFinishLaunching
    // calls initEnglishWordDictionary). No extra setup needed for the hosted test target.

    override class func tearDown() {
        phtvCustomDictionaryClear()
        super.tearDown()
    }

    // MARK: - Per-test setup

    override func setUp() {
        super.setUp()
        ensureBuiltInDictionariesLoaded()
        // Reset runtime to known defaults for each test.
        PHTVEngineRuntimeFacade.setCurrentLanguage(1)           // Vietnamese
        PHTVEngineRuntimeFacade.setCurrentInputType(0)          // Telex
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(1)
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.englishOnly.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(0)
        PHTVEngineRuntimeFacade.setCheckSpelling(1)
        PHTVEngineRuntimeFacade.setUseModernOrthography(1)
        PHTVEngineRuntimeFacade.setQuickTelex(0)
        PHTVEngineRuntimeFacade.setFreeMark(0)
        PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(1)
        PHTVEngineRuntimeFacade.setCustomConsonants(PHTVCustomConsonants.defaults)
        PHTVEngineRuntimeFacade.setQuickStartConsonant(0)
        PHTVEngineRuntimeFacade.setQuickEndConsonant(0)
        PHTVEngineRuntimeFacade.setUseMacro(0)
        phtvCustomDictionaryClear()
        engineInitialize()
    }

    private func ensureBuiltInDictionariesLoaded(file: StaticString = #filePath, line: UInt = #line) {
        if phtvDictionaryIsEnglishInitialized() == 0 {
            guard let enPath = Bundle.main.path(forResource: "en_dict", ofType: "bin") else {
                XCTFail("Missing en_dict.bin in app bundle", file: file, line: line)
                return
            }
            XCTAssertTrue(
                PHTVEngineDataBridge.initializeEnglishDictionary(atPath: enPath),
                "Failed to initialize built-in English dictionary",
                file: file,
                line: line
            )
        }

        if phtvDictionaryVietnameseWordCount() == 0 {
            guard let viPath = Bundle.main.path(forResource: "vi_dict", ofType: "bin") else {
                XCTFail("Missing vi_dict.bin in app bundle", file: file, line: line)
                return
            }
            XCTAssertTrue(
                PHTVEngineDataBridge.initializeVietnameseDictionary(atPath: viPath),
                "Failed to initialize built-in Vietnamese dictionary",
                file: file,
                line: line
            )
        }
    }

    func testFinalCutTimelinePrefixDoesNotLeakIntoFirstMarkerWord() {
        let engine = PHTVVietnameseEngine()
        engine.vKeyInit()
        engine.startNewSession()
        feed(engine, [KEY_M, KEY_M, KEY_T, KEY_I, KEY_E, KEY_E, KEY_N, KEY_G, KEY_S])
        XCTAssertNotEqual(renderedTypingWord(engine), "mmtiếng")
        XCTAssertTrue(engine.tempDisableKey, "Timeline keys poison spelling until the session is discarded")
        engine.resetInputSession()
        feed(engine, [KEY_T, KEY_I, KEY_E, KEY_E, KEY_N, KEY_G, KEY_S])
        XCTAssertEqual(renderedTypingWord(engine), "tiếng")
    }

    func testFocusResetDiscardsHistoryMacroAndTemporaryDisableState() {
        let engine = PHTVVietnameseEngine()
        engine.vKeyInit()
        engine.startNewSession()
        feed(engine, [KEY_M, KEY_M, KEY_SPACE, KEY_T, KEY_I])
        engine.hMacroKey = [UInt32(KEY_M)]
        engine.hMacroRawKey = [UInt32(KEY_M)]
        engine.vTempOffEngine(true)
        engine.resetInputSession()
        XCTAssertFalse(engine.willTempOffEngine)
        XCTAssertTrue(engine.typingStates.isEmpty)
        XCTAssertTrue(engine.hMacroKey.isEmpty)
        XCTAssertTrue(engine.hMacroRawKey.isEmpty)
        // Backspace at the start of the new field must not resurrect timeline keys.
        feed(engine, [KEY_DELETE, KEY_T, KEY_I, KEY_E, KEY_E, KEY_N, KEY_G, KEY_S])
        XCTAssertEqual(renderedTypingWord(engine), "tiếng")
    }

    func testFocusResetCannotEmitAnEnglishRestoreForPreviousField() {
        setCustomEnglishWords(["terminal"])
        feedWord("terminal")
        PHTVEngineSessionService.requestNewSessionInternal(allowUppercasePrime: false)
        XCTAssertEqual(engineHookCode(), HookCodeState.doNothing.rawValue)
        XCTAssertEqual(engineHookBackspaceCount(), 0)
        XCTAssertEqual(engineHookNewCharCount(), 0)
        XCTAssertEqual(
            runtimeRenderedKeySequence("tieengs".map { (keyCode(for: $0), UInt8(0)) }, resetSession: false),
            "tiếng"
        )
    }

    func testUppercaseDAbbreviationsSurviveAutomaticRestore() {
        for mode in [AutoRestoreEnglishMode.englishOnly, .nonVietnamese] {
            PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(mode.rawValue))
            for (raw, expected) in [("DDKKD", "ĐKKD"), ("DDN", "ĐN"), ("DDL", "ĐL"), ("HDD", "HĐ"), ("GDD", "GĐ")] {
                for caps: UInt8 in [1, 2] {
                    let events = raw.lowercased().map { (keyCode(for: $0), caps) } + [(KEY_SPACE, UInt8(0))]
                    XCTAssertEqual(runtimeRenderedKeySequence(events), expected + " ", "\(raw), mode=\(mode), caps=\(caps)")
                }
            }
        }
    }

    func testTuChoiAcrossMarkOrders() {
        for raw in ["Tuwf choois", "Tuwf chois", "Tuwf choosi", "Tuwf chosoi"] {
            let expected = raw == "Tuwf chois" ? "Từ chói" : "Từ chối"
            XCTAssertEqual(runtimeRenderedKeySequence(raw.map { runtimeKeyEvent(for: $0) }), expected, raw)
        }
    }

    func testCustomTwoLetterInitialAcceptsToneAndSurvivesRestore() {
        defer { PHTVEngineRuntimeFacade.setCustomConsonants(PHTVCustomConsonants.defaults) }
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setCustomConsonants(["BL", "DZ"])
        XCTAssertEqual(runtimeRenderedToken("blaas "), "blấ ")
        XCTAssertEqual(runtimeRenderedToken("dzaas "), "dzấ ")
        // A two-letter initial must not implicitly enable every single-letter initial.
        XCTAssertEqual(runtimeRenderedToken("zaas "), "zaas ")
        PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(0)
        XCTAssertEqual(runtimeRenderedToken("blaas "), "blaas ")
        XCTAssertEqual(runtimeRenderedToken("tieengs "), "tiếng ")
    }

    func testEmptyCustomInitialsKeepStandardVietnameseAndQuickConsonants() {
        defer { PHTVEngineRuntimeFacade.setCustomConsonants(PHTVCustomConsonants.defaults) }
        PHTVEngineRuntimeFacade.setCustomConsonants([])
        XCTAssertEqual(runtimeRenderedToken("tieengs vieetj"), "tiếng việt")
        PHTVEngineRuntimeFacade.setQuickStartConsonant(1)
        XCTAssertEqual(runtimeRenderedToken("fas "), "phá ")
    }

    func testUppercaseDAbbreviationDoesNotProtectEnglishWordsWithVowels() {
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        XCTAssertEqual(runtimeRenderedKeySequence("ADDED ".map { runtimeKeyEvent(for: $0) }), "ADDED ")
        for inputType: Int32 in [0, 2, 3] {
            PHTVEngineRuntimeFacade.setCurrentInputType(inputType)
            XCTAssertEqual(runtimeRenderedKeySequence("DDN,".map { ($0 == "," ? KEY_COMMA : keyCode(for: Character(String($0).lowercased())), UInt8($0 == "," ? 0 : 1)) }), "ĐN,")
        }
    }

    // MARK: - Helpers

    private func setCustomWords(english: [String] = [], vietnamese: [String] = []) {
        phtvCustomDictionaryClear()
        guard !english.isEmpty || !vietnamese.isEmpty else { return }
        var json = "["
        var entryIndex = 0
        for w in english {
            if entryIndex > 0 { json += "," }
            json += "{\"word\":\"\(w)\",\"type\":\"en\"}"
            entryIndex += 1
        }
        for w in vietnamese {
            if entryIndex > 0 { json += "," }
            json += "{\"word\":\"\(w)\",\"type\":\"vi\"}"
            entryIndex += 1
        }
        json += "]"
        phtvCustomDictionaryLoadJSON(json, Int32(json.utf8.count))
    }

    private func setCustomEnglishWords(_ words: [String]) {
        setCustomWords(english: words)
    }

    private func setCustomVietnameseWords(_ words: [String]) {
        setCustomWords(vietnamese: words)
    }

    private func keyCode(for ch: Character) -> UInt16 {
        switch ch {
        case "a": return KEY_A; case "b": return KEY_B; case "c": return KEY_C
        case "d": return KEY_D; case "e": return KEY_E; case "f": return KEY_F
        case "g": return KEY_G; case "h": return KEY_H; case "i": return KEY_I
        case "j": return KEY_J; case "k": return KEY_K; case "l": return KEY_L
        case "m": return KEY_M; case "n": return KEY_N; case "o": return KEY_O
        case "p": return KEY_P; case "q": return KEY_Q; case "r": return KEY_R
        case "s": return KEY_S; case "t": return KEY_T; case "u": return KEY_U
        case "v": return KEY_V; case "w": return KEY_W; case "x": return KEY_X
        case "y": return KEY_Y; case "z": return KEY_Z
        case "0": return KEY_0; case "1": return KEY_1; case "2": return KEY_2
        case "3": return KEY_3; case "4": return KEY_4; case "5": return KEY_5
        case "6": return KEY_6; case "7": return KEY_7; case "8": return KEY_8
        case "9": return KEY_9
        default:  return KEY_SPACE
        }
    }

    private func feedWord(_ token: String) {
        for ch in token {
            let code = keyCode(for: ch)
            engineHandleEvent(eventKeyboard, stateKeyDown, code, 0, 0)
        }
    }

    private func feed(_ engine: PHTVVietnameseEngine, _ codes: [UInt16]) {
        for code in codes {
            engine.vKeyHandleEvent(
                event: .keyboard,
                state: .keyDown,
                data: code,
                capsStatus: 0,
                otherControlKey: false
            )
        }
    }

    private func detectorKeyStates(for token: String) -> [UInt32] {
        token.map { UInt32(keyCode(for: $0)) }
    }

    private func isRestore(_ code: Int32) -> Bool {
        code == HookCodeState.restore.rawValue ||
        code == HookCodeState.restoreAndStartNewSession.rawValue
    }

    private func decodeOutputCharacter(_ data: UInt32, codeTable: Int32) -> UInt16 {
        let capsMask = EngineBitMask.caps
        let pureCharacterMask = EngineBitMask.pureCharacter
        let charCodeMask = EngineBitMask.charCode

        if (data & pureCharacterMask) != 0 {
            return UInt16(truncatingIfNeeded: data & ~capsMask)
        }
        if (data & charCodeMask) == 0 {
            return EngineMacroKeyMap.character(for: data)
        }
        if codeTable == Int32(CodeTable.unicode.toIndex()) {
            return UInt16(truncatingIfNeeded: data & 0xFFFF)
        }
        return EnginePackedData.lowByte(data)
    }

    private func hookOutputWord() -> String {
        let count = Int(engineHookNewCharCount())
        guard count > 0 else { return "" }
        let codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        var scalars: [UnicodeScalar] = []
        scalars.reserveCapacity(count)
        for i in stride(from: count - 1, through: 0, by: -1) {
            let codePoint = decodeOutputCharacter(engineHookCharAt(Int32(i)), codeTable: codeTable)
            guard codePoint != 0, let scalar = UnicodeScalar(Int(codePoint)) else { continue }
            scalars.append(scalar)
        }
        return String(String.UnicodeScalarView(scalars))
    }

    private func renderedTypingWord(_ engine: PHTVVietnameseEngine) -> String {
        let codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        var scalars: [UnicodeScalar] = []
        scalars.reserveCapacity(engine.idx)
        for i in 0..<engine.idx {
            let packed = engine.getCharacterCode(engine.typingWord[i])
            let codePoint = decodeOutputCharacter(packed, codeTable: codeTable)
            guard codePoint != 0, let scalar = UnicodeScalar(Int(codePoint)) else { continue }
            scalars.append(scalar)
        }
        return String(String.UnicodeScalarView(scalars))
    }

    private func renderedToken(_ token: String) -> String {
        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()
        for ch in token {
            engine.vKeyHandleEvent(
                event: .keyboard,
                state: .keyDown,
                data: keyCode(for: ch),
                capsStatus: 0,
                otherControlKey: false
            )
        }
        return renderedTypingWord(engine)
    }

    private func runtimeEmittedWord(for keycode: UInt16, capsStatus: UInt8 = 0) -> String {
        let codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        let count = Int(engineHookNewCharCount())
        var scalars: [UnicodeScalar] = []
        scalars.reserveCapacity(count + 1)

        if count > 0 {
            for i in stride(from: count - 1, through: 0, by: -1) {
                let codePoint = decodeOutputCharacter(engineHookCharAt(Int32(i)), codeTable: codeTable)
                guard codePoint != 0, let scalar = UnicodeScalar(Int(codePoint)) else { continue }
                scalars.append(scalar)
            }
        }

        if isRestore(engineHookCode()) {
            let rawKey = UInt32(keycode) | (capsStatus != 0 ? EngineBitMask.caps : 0)
            let codePoint = EngineMacroKeyMap.character(for: rawKey)
            if codePoint != 0, let scalar = UnicodeScalar(Int(codePoint)) {
                scalars.append(scalar)
            }
        }

        return String(String.UnicodeScalarView(scalars))
    }

    private func runtimeRenderedToken(_ token: String) -> String {
        runtimeRenderedKeySequence(token.map { (keyCode(for: $0), UInt8(0)) })
    }

    private func runtimeKeyEvent(for character: Character) -> (keyCode: UInt16, capsStatus: UInt8) {
        let text = String(character)
        let lowercasedCharacter = Character(text.lowercased())
        let isUppercase = text != text.lowercased()
        return (keyCode(for: lowercasedCharacter), isUppercase ? 1 : 0)
    }

    private func runtimeRenderedKeySequence(
        _ events: [(keyCode: UInt16, capsStatus: UInt8)],
        resetSession: Bool = true
    ) -> String {
        if resetSession {
            engineInitialize()
            engineStartNewSession()
        }
        var output = ""

        for event in events {
            let code = event.keyCode
            engineHandleEvent(eventKeyboard, stateKeyDown, code, event.capsStatus, 0)

            if engineHookCode() == HookCodeState.doNothing.rawValue {
                let rawKey = UInt32(code) | (event.capsStatus != 0 ? EngineBitMask.caps : 0)
                if let scalar = UnicodeScalar(Int(EngineMacroKeyMap.character(for: rawKey))) {
                    output.unicodeScalars.append(scalar)
                }
                continue
            }

            if !resetSession {
                XCTAssertLessThanOrEqual(Int(engineHookBackspaceCount()), output.count,
                                         "Recovery must not delete text from before the new typing session")
            }
            let backspaceCount = min(Int(engineHookBackspaceCount()), output.count)
            if backspaceCount > 0 {
                output.removeLast(backspaceCount)
            }

            output += runtimeEmittedWord(for: code, capsStatus: event.capsStatus)
        }

        return output
    }

    func testMacroExcludedAppStillTypesVietnameseWithTelexAndVNI() {
        let previousMacro = PHTVEngineRuntimeFacade.useMacro()
        let previousCodeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        PHTVEngineRuntimeFacade.setMacroExcludedBundleIDs(["com.example.Editor"])
        PHTVEngineRuntimeFacade.configureMacroTarget(bundleIdentifier: "com.example.Editor")
        PHTVEngineRuntimeFacade.setUseMacro(1)
        PHTVEngineRuntimeFacade.setCurrentCodeTable(0)
        defer {
            PHTVEngineRuntimeFacade.setMacroExcludedBundleIDs([])
            PHTVEngineRuntimeFacade.configureMacroTarget(bundleIdentifier: nil)
            PHTVEngineRuntimeFacade.setUseMacro(previousMacro)
            PHTVEngineRuntimeFacade.setCurrentInputType(0)
            PHTVEngineRuntimeFacade.setCurrentCodeTable(previousCodeTable)
            engineInitialize()
        }
        for (inputType, token) in [(Int32(0), "tieengs vieetj"), (Int32(1), "tie6ng1 vie6t5")] {
            PHTVEngineRuntimeFacade.setCurrentInputType(inputType)
            let events = token.map { (keyCode(for: $0), UInt8(0)) }
            XCTAssertEqual(runtimeRenderedKeySequence(events), "tiếng việt")
        }
    }

    private func runSpaceCase(
        _ token: String,
        customEnglish: [String] = [],
        expectRestore: Bool,
        autoRestoreEnglish: Bool = true,
        autoRestoreMode: AutoRestoreEnglishMode = .englishOnly,
        allowConsonantZFWJ: Bool? = nil,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        setCustomEnglishWords(customEnglish)
        let saved = PHTVEngineRuntimeFacade.autoRestoreEnglishWord()
        let savedMode = PHTVEngineRuntimeFacade.autoRestoreEnglishWordMode()
        let savedWrongSpelling = PHTVEngineRuntimeFacade.restoreIfWrongSpelling()
        let savedAllowConsonantZFWJ = PHTVEngineRuntimeFacade.allowConsonantZFWJ()
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(autoRestoreEnglish ? 1 : 0)
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(autoRestoreMode.rawValue))
        if let allowConsonantZFWJ {
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(allowConsonantZFWJ ? 1 : 0)
        }
        let wrongSpellingFallback: Int32 = autoRestoreEnglish && autoRestoreMode.enablesWrongSpellingFallback ? 1 : 0
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(wrongSpellingFallback)
        defer {
            PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(saved)
            PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(savedMode)
            PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(savedWrongSpelling)
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(savedAllowConsonantZFWJ)
        }
        engineInitialize()
        feedWord(token)
        engineHandleEvent(eventKeyboard, stateKeyDown, KEY_SPACE, 0, 0)
        let restored = isRestore(engineHookCode())
        XCTAssertEqual(restored, expectRestore,
            "SPACE: token='\(token)' expectRestore=\(expectRestore) got code=\(engineHookCode())",
            file: file, line: line)
    }

    private func runWordBreakCase(
        _ token: String,
        customEnglish: [String] = [],
        expectRestore: Bool,
        autoRestoreEnglish: Bool = true,
        autoRestoreMode: AutoRestoreEnglishMode = .englishOnly,
        allowConsonantZFWJ: Bool? = nil,
        breakKey: UInt16 = KEY_DOT,
        breakCaps: UInt8 = 0,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        setCustomEnglishWords(customEnglish)
        let saved = PHTVEngineRuntimeFacade.autoRestoreEnglishWord()
        let savedMode = PHTVEngineRuntimeFacade.autoRestoreEnglishWordMode()
        let savedWrongSpelling = PHTVEngineRuntimeFacade.restoreIfWrongSpelling()
        let savedAllowConsonantZFWJ = PHTVEngineRuntimeFacade.allowConsonantZFWJ()
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(autoRestoreEnglish ? 1 : 0)
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(autoRestoreMode.rawValue))
        if let allowConsonantZFWJ {
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(allowConsonantZFWJ ? 1 : 0)
        }
        let wrongSpellingFallback: Int32 = autoRestoreEnglish && autoRestoreMode.enablesWrongSpellingFallback ? 1 : 0
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(wrongSpellingFallback)
        defer {
            PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(saved)
            PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(savedMode)
            PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(savedWrongSpelling)
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(savedAllowConsonantZFWJ)
        }
        engineInitialize()
        feedWord(token)
        engineHandleEvent(eventKeyboard, stateKeyDown, breakKey, breakCaps, 0)
        let restored = isRestore(engineHookCode())
        XCTAssertEqual(restored, expectRestore,
            "BREAK(key=\(breakKey),caps=\(breakCaps)): token='\(token)' expectRestore=\(expectRestore) got code=\(engineHookCode())",
            file: file, line: line)
    }

    private func withInputType<T>(_ inputType: Int32, perform body: () throws -> T) rethrows -> T {
        let savedInputType = PHTVEngineRuntimeFacade.currentInputType()
        PHTVEngineRuntimeFacade.setCurrentInputType(inputType)
        defer { PHTVEngineRuntimeFacade.setCurrentInputType(savedInputType) }
        return try body()
    }

    func testUppercaseFirstCharStillAppliesAfterSingleDotAndSpace() {
        let savedUppercase = PHTVEngineRuntimeFacade.upperCaseFirstChar()
        PHTVEngineRuntimeFacade.setUpperCaseFirstChar(1)
        defer { PHTVEngineRuntimeFacade.setUpperCaseFirstChar(savedUppercase) }

        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()

        feed(engine, [KEY_A, KEY_B, KEY_C, KEY_DOT, KEY_SPACE, KEY_D])

        XCTAssertEqual(renderedTypingWord(engine), "D")
    }

    func testUppercaseFirstCharDoesNotApplyAfterEllipsisAndSpace() {
        let savedUppercase = PHTVEngineRuntimeFacade.upperCaseFirstChar()
        PHTVEngineRuntimeFacade.setUpperCaseFirstChar(1)
        defer { PHTVEngineRuntimeFacade.setUpperCaseFirstChar(savedUppercase) }

        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()

        feed(engine, [KEY_A, KEY_B, KEY_C, KEY_DOT, KEY_DOT, KEY_DOT, KEY_SPACE, KEY_D])

        XCTAssertEqual(renderedTypingWord(engine), "d")
    }

    func testUppercaseFirstCharAppliesAfterDoubleSpaceWhenPeriodSubstitutionEnabled() {
        // macOS turns two spaces into ". "; with the feature on, the next
        // word must still be auto-capitalized (issue: uppercase stopped
        // working when "add period on double-space" was enabled).
        let savedUppercase = PHTVEngineRuntimeFacade.upperCaseFirstChar()
        let savedDoubleSpace = PHTVEngineRuntimeFacade.doubleSpacePeriod()
        PHTVEngineRuntimeFacade.setUpperCaseFirstChar(1)
        PHTVEngineRuntimeFacade.setDoubleSpacePeriod(1)
        defer {
            PHTVEngineRuntimeFacade.setUpperCaseFirstChar(savedUppercase)
            PHTVEngineRuntimeFacade.setDoubleSpacePeriod(savedDoubleSpace)
        }

        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()

        feed(engine, [KEY_A, KEY_B, KEY_C, KEY_SPACE, KEY_SPACE, KEY_D])

        XCTAssertEqual(renderedTypingWord(engine), "D")
    }

    func testDoubleSpaceDoesNotCapitalizeWhenPeriodSubstitutionDisabled() {
        let savedUppercase = PHTVEngineRuntimeFacade.upperCaseFirstChar()
        let savedDoubleSpace = PHTVEngineRuntimeFacade.doubleSpacePeriod()
        PHTVEngineRuntimeFacade.setUpperCaseFirstChar(1)
        PHTVEngineRuntimeFacade.setDoubleSpacePeriod(0)
        defer {
            PHTVEngineRuntimeFacade.setUpperCaseFirstChar(savedUppercase)
            PHTVEngineRuntimeFacade.setDoubleSpacePeriod(savedDoubleSpace)
        }

        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()

        feed(engine, [KEY_A, KEY_B, KEY_C, KEY_SPACE, KEY_SPACE, KEY_D])

        XCTAssertEqual(renderedTypingWord(engine), "d")
    }

    func testSingleSpaceDoesNotCapitalizeWhenPeriodSubstitutionEnabled() {
        let savedUppercase = PHTVEngineRuntimeFacade.upperCaseFirstChar()
        let savedDoubleSpace = PHTVEngineRuntimeFacade.doubleSpacePeriod()
        PHTVEngineRuntimeFacade.setUpperCaseFirstChar(1)
        PHTVEngineRuntimeFacade.setDoubleSpacePeriod(1)
        defer {
            PHTVEngineRuntimeFacade.setUpperCaseFirstChar(savedUppercase)
            PHTVEngineRuntimeFacade.setDoubleSpacePeriod(savedDoubleSpace)
        }

        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()

        // A single space between words must not trigger sentence capitalization.
        feed(engine, [KEY_A, KEY_B, KEY_C, KEY_SPACE, KEY_D])

        XCTAssertEqual(renderedTypingWord(engine), "d")
    }

    private func runQuickConsonantSpaceCase(
        _ token: String,
        customEnglish: [String] = [],
        quickStart: Bool,
        quickEnd: Bool,
        autoRestoreMode: AutoRestoreEnglishMode = .englishOnly,
        allowConsonantZFWJ: Bool? = nil,
        expectedOutput: String,
        expectedBackspaceCount: Int,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        setCustomEnglishWords(customEnglish)
        let savedQuickStart = PHTVEngineRuntimeFacade.quickStartConsonant()
        let savedQuickEnd = PHTVEngineRuntimeFacade.quickEndConsonant()
        let savedAutoRestoreMode = PHTVEngineRuntimeFacade.autoRestoreEnglishWordMode()
        let savedWrongSpelling = PHTVEngineRuntimeFacade.restoreIfWrongSpelling()
        let savedAllowConsonantZFWJ = PHTVEngineRuntimeFacade.allowConsonantZFWJ()
        defer {
            PHTVEngineRuntimeFacade.setQuickStartConsonant(savedQuickStart)
            PHTVEngineRuntimeFacade.setQuickEndConsonant(savedQuickEnd)
            PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(savedAutoRestoreMode)
            PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(savedWrongSpelling)
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(savedAllowConsonantZFWJ)
        }

        PHTVEngineRuntimeFacade.setQuickStartConsonant(quickStart ? 1 : 0)
        PHTVEngineRuntimeFacade.setQuickEndConsonant(quickEnd ? 1 : 0)
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(autoRestoreMode.rawValue))
        let wrongSpellingFallback: Int32 = autoRestoreMode.enablesWrongSpellingFallback ? 1 : 0
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(wrongSpellingFallback)
        if let allowConsonantZFWJ {
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(allowConsonantZFWJ ? 1 : 0)
        }

        engineInitialize()
        feedWord(token)
        engineHandleEvent(eventKeyboard, stateKeyDown, KEY_SPACE, 0, 0)

        XCTAssertTrue(
            isRestore(engineHookCode()),
            "Quick consonant should trigger restore flow, got code=\(engineHookCode())",
            file: file, line: line
        )
        XCTAssertEqual(
            Int(engineHookBackspaceCount()),
            expectedBackspaceCount,
            "Unexpected backspace count for token='\(token)'",
            file: file, line: line
        )
        XCTAssertEqual(
            hookOutputWord(),
            expectedOutput,
            "SPACE quick-consonant mismatch for token='\(token)'",
            file: file, line: line
        )
    }

    private func runQuickConsonantWordBreakCase(
        _ token: String,
        customEnglish: [String] = [],
        quickStart: Bool,
        quickEnd: Bool,
        autoRestoreMode: AutoRestoreEnglishMode = .englishOnly,
        allowConsonantZFWJ: Bool? = nil,
        breakKey: UInt16 = KEY_COMMA,
        breakCaps: UInt8 = 0,
        expectedOutput: String,
        expectedBackspaceCount: Int,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        setCustomEnglishWords(customEnglish)
        let savedQuickStart = PHTVEngineRuntimeFacade.quickStartConsonant()
        let savedQuickEnd = PHTVEngineRuntimeFacade.quickEndConsonant()
        let savedAutoRestoreMode = PHTVEngineRuntimeFacade.autoRestoreEnglishWordMode()
        let savedWrongSpelling = PHTVEngineRuntimeFacade.restoreIfWrongSpelling()
        let savedAllowConsonantZFWJ = PHTVEngineRuntimeFacade.allowConsonantZFWJ()
        defer {
            PHTVEngineRuntimeFacade.setQuickStartConsonant(savedQuickStart)
            PHTVEngineRuntimeFacade.setQuickEndConsonant(savedQuickEnd)
            PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(savedAutoRestoreMode)
            PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(savedWrongSpelling)
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(savedAllowConsonantZFWJ)
        }

        PHTVEngineRuntimeFacade.setQuickStartConsonant(quickStart ? 1 : 0)
        PHTVEngineRuntimeFacade.setQuickEndConsonant(quickEnd ? 1 : 0)
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(autoRestoreMode.rawValue))
        let wrongSpellingFallback: Int32 = autoRestoreMode.enablesWrongSpellingFallback ? 1 : 0
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(wrongSpellingFallback)
        if let allowConsonantZFWJ {
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(allowConsonantZFWJ ? 1 : 0)
        }

        engineInitialize()
        feedWord(token)
        engineHandleEvent(eventKeyboard, stateKeyDown, breakKey, breakCaps, 0)

        XCTAssertTrue(
            isRestore(engineHookCode()),
            "Quick consonant should trigger restore flow, got code=\(engineHookCode())",
            file: file, line: line
        )
        XCTAssertEqual(
            Int(engineHookBackspaceCount()),
            expectedBackspaceCount,
            "Unexpected backspace count for token='\(token)' on break key=\(breakKey)",
            file: file, line: line
        )
        XCTAssertEqual(
            hookOutputWord(),
            expectedOutput,
            "BREAK(key=\(breakKey),caps=\(breakCaps)) quick-consonant mismatch for token='\(token)'",
            file: file, line: line
        )
    }

    // MARK: - Space tests

    func testCustomEnglishTerminalRestoresOnSpace() {
        runSpaceCase("terminal", customEnglish: ["terminal"], expectRestore: true)
    }

    func testCustomEnglishQesDoesNotRestoreOnSpaceWhenTypingStaysEnglish() {
        runSpaceCase("qes", customEnglish: ["qes"], expectRestore: false)
    }

    func testAlnumInt1234NoRestoreOnSpace() {
        runSpaceCase("int1234", customEnglish: ["int"], expectRestore: false)
    }

    func testTelexConflictTerminal1234RestoresOnSpace() {
        runSpaceCase("terminal1234", customEnglish: ["terminal"], expectRestore: true)
    }

    func testWrongSpellingUserDoesNotRestoreOnSpace() {
        runSpaceCase("user", expectRestore: false, autoRestoreEnglish: false)
    }

    func testLapazBrandWordsRestoreFromBuiltInDictionary() {
        // Brand names added to the built-in English dictionary must trigger
        // auto-restore so they type as-is instead of being Telex-mangled
        // ("lapazfoods" -> "lâpzfôds" without the dictionary entry).
        runSpaceCase("lapaz", expectRestore: true)
        runSpaceCase("lapazfood", expectRestore: true)
        runSpaceCase("lapazfoods", expectRestore: true)
    }

    // MARK: - Issue #180: trailing Telex W in English words

    func testIssue180WindowStaysEnglishAsSoonAsFinalWIsTyped() {
        XCTAssertEqual(runtimeRenderedToken("window"), "window")
    }

    func testIssue180ImmediateRestoreUsesOneCompleteReplacementSignal() {
        engineInitialize()
        feedWord("window")

        XCTAssertEqual(engineHookCode(), HookCodeState.willProcess.rawValue)
        XCTAssertEqual(engineHookBackspaceCount(), 5)
        XCTAssertEqual(engineHookNewCharCount(), 6)
        XCTAssertEqual(hookOutputWord(), "window")
    }

    func testIssue180RestoresEnglishWordsAcrossTelexConflictPositions() {
        let words = [
            "window", "windows", "willow", "allow", "follow", "yellow",
            "shadow", "workflow", "windowed"
        ]
        setCustomEnglishWords(words)

        for word in words {
            XCTAssertEqual(runtimeRenderedToken(word), word, word)
        }
    }

    func testIssue180KeepsVietnameseTelexPrecedence() {
        let cases: [(keys: String, output: String)] = [
            ("thuowng", "thương"),
            ("truowngf", "trường"),
            ("tieengs", "tiếng"),
            ("dduwowngf", "đường"),
            ("dawks", "dắk"),
            ("lawks", "lắk"),
            ("hoom", "hôm"),
            ("homo", "hôm"),
            ("mowis", "mới"),
            ("nghieeng", "nghiêng")
        ]

        for item in cases {
            XCTAssertEqual(runtimeRenderedToken(item.keys), item.output, item.keys)
        }
    }

    func testIssue180CustomVietnameseDictionaryOverridesEnglishDictionary() {
        setCustomWords(english: ["window"], vietnamese: ["window"])
        engineInitialize()
        feedWord("window")

        XCTAssertEqual(engineHookCode(), HookCodeState.doNothing.rawValue)
        XCTAssertEqual(engineHookBackspaceCount(), 0)
    }

    func testIssue180RespectsDisabledAutoEnglishRestore() {
        let saved = PHTVEngineRuntimeFacade.autoRestoreEnglishWord()
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(0)
        defer { PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(saved) }

        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()
        feed(engine, [KEY_W, KEY_I, KEY_N, KEY_D, KEY_O, KEY_W])

        XCTAssertFalse(engine.autoEnglishSessionActive)
    }

    func testIssue180WorksWithOldAndModernOrthography() {
        let saved = PHTVEngineRuntimeFacade.useModernOrthography()
        defer { PHTVEngineRuntimeFacade.setUseModernOrthography(saved) }

        for value: Int32 in [0, 1] {
            PHTVEngineRuntimeFacade.setUseModernOrthography(value)
            XCTAssertEqual(runtimeRenderedToken("window"), "window", "modernOrthography=\(value)")
        }
    }

    func testIssue180WorksAcrossTelexVariantsAndLeavesVNIUnchanged() {
        let saved = PHTVEngineRuntimeFacade.currentInputType()
        defer { PHTVEngineRuntimeFacade.setCurrentInputType(saved) }

        for inputType: Int32 in [0, 2, 3] {
            PHTVEngineRuntimeFacade.setCurrentInputType(inputType)
            XCTAssertEqual(runtimeRenderedToken("window"), "window", "inputType=\(inputType)")
        }

        PHTVEngineRuntimeFacade.setCurrentInputType(1)
        XCTAssertEqual(runtimeRenderedToken("window"), "window", "VNI must keep ordinary letters raw")
    }

    func testIssue180PreservesShiftAndCapsLock() {
        let windowCodes = "window".map { keyCode(for: $0) }

        var titleCase = windowCodes.map { (keyCode: $0, capsStatus: UInt8(0)) }
        titleCase[0].capsStatus = 1
        XCTAssertEqual(runtimeRenderedKeySequence(titleCase), "Window")

        var capsLockTitleCase = windowCodes.map { (keyCode: $0, capsStatus: UInt8(0)) }
        capsLockTitleCase[0].capsStatus = 2
        XCTAssertEqual(runtimeRenderedKeySequence(capsLockTitleCase), "Window")

        let uppercase = windowCodes.map { (keyCode: $0, capsStatus: UInt8(1)) }
        XCTAssertEqual(runtimeRenderedKeySequence(uppercase), "WINDOW")
    }

    func testIssue180WorksAcrossCompatibilityOptionCombinations() {
        let savedCheckSpelling = PHTVEngineRuntimeFacade.checkSpelling()
        let savedQuickTelex = PHTVEngineRuntimeFacade.quickTelex()
        let savedFreeMark = PHTVEngineRuntimeFacade.freeMark()
        let savedAllowConsonant = PHTVEngineRuntimeFacade.allowConsonantZFWJ()
        let savedUseMacro = PHTVEngineRuntimeFacade.useMacro()
        defer {
            PHTVEngineRuntimeFacade.setCheckSpelling(savedCheckSpelling)
            PHTVEngineRuntimeFacade.setQuickTelex(savedQuickTelex)
            PHTVEngineRuntimeFacade.setFreeMark(savedFreeMark)
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(savedAllowConsonant)
            PHTVEngineRuntimeFacade.setUseMacro(savedUseMacro)
        }

        for checkSpelling: Int32 in [0, 1] {
            for quickTelex: Int32 in [0, 1] {
                for freeMark: Int32 in [0, 1] {
                    for allowConsonant: Int32 in [0, 1] {
                        for useMacro: Int32 in [0, 1] {
                            PHTVEngineRuntimeFacade.setCheckSpelling(checkSpelling)
                            PHTVEngineRuntimeFacade.setQuickTelex(quickTelex)
                            PHTVEngineRuntimeFacade.setFreeMark(freeMark)
                            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(allowConsonant)
                            PHTVEngineRuntimeFacade.setUseMacro(useMacro)

                            XCTAssertEqual(
                                runtimeRenderedToken("window"),
                                "window",
                                "spell=\(checkSpelling), quick=\(quickTelex), free=\(freeMark), " +
                                    "extended=\(allowConsonant), macro=\(useMacro)"
                            )
                        }
                    }
                }
            }
        }
    }

    func testIssue180QuickTelexExpansionIsReplacedByRawEnglishWord() {
        let savedCheckSpelling = PHTVEngineRuntimeFacade.checkSpelling()
        let savedQuickTelex = PHTVEngineRuntimeFacade.quickTelex()
        PHTVEngineRuntimeFacade.setCheckSpelling(1)
        PHTVEngineRuntimeFacade.setQuickTelex(1)
        defer {
            PHTVEngineRuntimeFacade.setCheckSpelling(savedCheckSpelling)
            PHTVEngineRuntimeFacade.setQuickTelex(savedQuickTelex)
        }

        engineInitialize()
        engineStartNewSession()
        feedWord("window")
        XCTAssertEqual(engineHookCode(), HookCodeState.willProcess.rawValue)
        XCTAssertEqual(engineHookNewCharCount(), 6)
        XCTAssertEqual(hookOutputWord(), "window")

        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()
        feed(engine, [KEY_W, KEY_I, KEY_N, KEY_D, KEY_O, KEY_W])

        XCTAssertTrue(engine.autoEnglishSessionActive)
        XCTAssertFalse(engine.hasQuickTelexExpansionInSession)
        XCTAssertEqual(engine.stateIdx, 6)
        XCTAssertEqual(renderedTypingWord(engine), "window")
    }

    func testIssue180WorksAcrossAllCodeTables() {
        let saved = PHTVEngineRuntimeFacade.currentCodeTable()
        defer { PHTVEngineRuntimeFacade.setCurrentCodeTable(saved) }

        for codeTable: Int32 in [0, 1, 2, 3, 4] {
            PHTVEngineRuntimeFacade.setCurrentCodeTable(codeTable)
            XCTAssertEqual(runtimeRenderedToken("window"), "window", "codeTable=\(codeTable)")
        }
    }

    func testIssue180BackspaceLeavesSessionEditable() {
        engineInitialize()
        feedWord("window")
        engineHandleEvent(eventKeyboard, stateKeyDown, KEY_DELETE, 0, 0)
        engineHandleEvent(eventKeyboard, stateKeyDown, KEY_W, 0, 0)

        XCTAssertEqual(engineHookCode(), HookCodeState.doNothing.rawValue)
        XCTAssertEqual(engineHookBackspaceCount(), 0)
    }

    func testIssue180DoesNotRestoreAgainOnFollowingSpaceOrPunctuation() {
        for breakKey in [KEY_SPACE, KEY_COMMA, KEY_DOT, KEY_ENTER, KEY_RETURN, KEY_TAB, KEY_SLASH] {
            engineInitialize()
            feedWord("window")

            engineHandleEvent(eventKeyboard, stateKeyDown, breakKey, 0, 0)
            XCTAssertEqual(
                engineHookCode(),
                HookCodeState.doNothing.rawValue,
                "breakKey=\(breakKey)"
            )
            XCTAssertEqual(engineHookBackspaceCount(), 0, "breakKey=\(breakKey)")
        }
    }

    func testAutoRestoreSkipsUnsafeStaleBufferInsteadOfDeletingPreviousWord() {
        setCustomEnglishWords(["terminal"])

        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()
        for (index, ch) in "terminal".enumerated() {
            engine.keyStates[index] = UInt32(keyCode(for: ch))
        }
        engine.stateIdx = 8
        engine.typingWord[0] = UInt32(KEY_A)
        engine.typingWord[1] = UInt32(KEY_B)
        engine.typingWord[2] = UInt32(KEY_C)
        for (index, ch) in "terminal".enumerated() {
            engine.typingWord[index + 3] = UInt32(keyCode(for: ch))
        }
        engine.idx = 11

        engine.handleSpace(state: .keyDown, data: KEY_SPACE)

        XCTAssertEqual(engine.hCode, HookCodeState.doNothing.rawValue)
        XCTAssertEqual(engine.hBPC, 0)
        XCTAssertEqual(engine.idx, 0)
        XCTAssertEqual(engine.stateIdx, 0)
    }

    // MARK: - Word-break (DOT) tests

    func testCustomEnglishTerminalRestoresOnDot() {
        runWordBreakCase("terminal", customEnglish: ["terminal"], expectRestore: true)
    }

    func testTelexConflictTerminal1234RestoresOnDot() {
        runWordBreakCase("terminal1234", customEnglish: ["terminal"], expectRestore: true)
    }

    func testAlnumInt1234NoRestoreOnDot() {
        runWordBreakCase("int1234", customEnglish: ["int"], expectRestore: false)
    }

    func testWrongSpellingUserDoesNotRestoreOnDot() {
        runWordBreakCase("user", expectRestore: false, autoRestoreEnglish: false)
    }

    // MARK: - Word-break (other punctuation) tests

    func testCustomEnglishRestoresOnComma() {
        runWordBreakCase("terminal", customEnglish: ["terminal"], expectRestore: true,
                         breakKey: KEY_COMMA)
    }

    func testCustomEnglishRestoresOnQuestionMark() {
        runWordBreakCase("terminal", customEnglish: ["terminal"], expectRestore: true,
                         breakKey: KEY_SLASH, breakCaps: 1)
    }

    func testCustomEnglishRestoresOnExclamationMark() {
        runWordBreakCase("terminal", customEnglish: ["terminal"], expectRestore: true,
                         breakKey: KEY_1, breakCaps: 1)
    }

    func testCustomEnglishRestoresOnLeftParenthesis() {
        runWordBreakCase("terminal", customEnglish: ["terminal"], expectRestore: true,
                         breakKey: KEY_9, breakCaps: 1)
    }

    func testCustomEnglishRestoresOnRightParenthesis() {
        runWordBreakCase("terminal", customEnglish: ["terminal"], expectRestore: true,
                         breakKey: KEY_0, breakCaps: 1)
    }

    func testCustomEnglishRestoresOnLeftBracket() {
        runWordBreakCase("terminal", customEnglish: ["terminal"], expectRestore: true,
                         breakKey: KEY_LEFT_BRACKET)
    }

    func testTelexConflictRestoresOnRightBracket() {
        runWordBreakCase("terminal1234", customEnglish: ["terminal"], expectRestore: true,
                         breakKey: KEY_RIGHT_BRACKET)
    }

    func testAlnumNoRestoreOnExclamationMark() {
        runWordBreakCase("int1234", customEnglish: ["int"], expectRestore: false,
                         breakKey: KEY_1, breakCaps: 1)
    }

    func testAlnumNoRestoreOnRightParenthesis() {
        runWordBreakCase("int1234", customEnglish: ["int"], expectRestore: false,
                         breakKey: KEY_0, breakCaps: 1)
    }

    func testWrongSpellingDoesNotRestoreOnExclamationMark() {
        runWordBreakCase("user", expectRestore: false, autoRestoreEnglish: false,
                         breakKey: KEY_1, breakCaps: 1)
    }

    // MARK: - Quick consonant tests

    func testQuickStartConsonantWorksWithAutoRestoreEnglishOn() {
        runQuickConsonantSpaceCase(
            "fan",
            customEnglish: ["fan"],
            quickStart: true,
            quickEnd: false,
            expectedOutput: "phan",
            expectedBackspaceCount: 3
        )
    }

    func testQuickEndConsonantWorksWithAutoRestoreEnglishOn() {
        runQuickConsonantSpaceCase(
            "nah",
            customEnglish: ["nah"],
            quickStart: false,
            quickEnd: true,
            expectedOutput: "nh",
            expectedBackspaceCount: 1
        )
    }

    func testQuickStartAndQuickEndWorkTogetherWithAutoRestoreEnglishOn() {
        runQuickConsonantSpaceCase(
            "fag",
            customEnglish: ["fag"],
            quickStart: true,
            quickEnd: true,
            expectedOutput: "phang",
            expectedBackspaceCount: 3
        )
    }

    func testQuickStartConsonantWorksInNonVietnameseAutoRestoreMode() {
        runQuickConsonantSpaceCase(
            "fan",
            customEnglish: ["fan"],
            quickStart: true,
            quickEnd: false,
            autoRestoreMode: .nonVietnamese,
            expectedOutput: "phan",
            expectedBackspaceCount: 3
        )
    }

    func testQuickStartConsonantWorksOnCommaWhenAllowConsonantZFWJIsEnabled() {
        runQuickConsonantWordBreakCase(
            "fan",
            customEnglish: ["fan"],
            quickStart: true,
            quickEnd: false,
            autoRestoreMode: .nonVietnamese,
            allowConsonantZFWJ: true,
            expectedOutput: "phan",
            expectedBackspaceCount: 3
        )
    }

    func testQuickEndConsonantWorksOnCommaInNonVietnameseAutoRestoreMode() {
        runQuickConsonantWordBreakCase(
            "nah",
            customEnglish: ["nah"],
            quickStart: false,
            quickEnd: true,
            autoRestoreMode: .nonVietnamese,
            expectedOutput: "nh",
            expectedBackspaceCount: 1
        )
    }

    // MARK: - Broader non-Vietnamese restoration

    func testKosovoDoesNotRestoreOnComma() {
        runWordBreakCase("koosvo", expectRestore: false, breakKey: KEY_COMMA)
    }

    func testKosovoDoesNotRestoreOnDot() {
        runWordBreakCase("koosvo", expectRestore: false)
    }

    func testRoothideDoesNotRestoreOnComma() {
        runWordBreakCase("roothide", expectRestore: false, breakKey: KEY_COMMA)
    }

    func testKosovoRestoresOnCommaInNonVietnameseMode() {
        runWordBreakCase("koosvo", expectRestore: true, autoRestoreMode: .nonVietnamese, breakKey: KEY_COMMA)
    }

    func testRoothideRestoresOnCommaInNonVietnameseMode() {
        runWordBreakCase("roothide", expectRestore: true, autoRestoreMode: .nonVietnamese, breakKey: KEY_COMMA)
    }

    func testProperNameRestoresOnlyInNonVietnameseMode() {
        // "haaland" becomes "hâland" in Telex. The broader policy keeps the raw name.
        runSpaceCase("haaland", expectRestore: true, autoRestoreMode: .nonVietnamese)
        runSpaceCase("haaland", expectRestore: false, autoRestoreMode: .englishOnly)
    }

    func testNonVietnameseWrongSpellingFallbackRejectsIncompleteRawHistory() {
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
        let engine = PHTVVietnameseEngine()
        engine.refreshRuntimeLayoutSnapshot()
        engine.startNewSession()
        engine.typingWord[0] = UInt32(KEY_A) | MARK_MASK
        engine.typingWord[1] = UInt32(KEY_B)
        engine.idx = 2
        engine.keyStates[0] = UInt32(KEY_A)
        engine.stateIdx = 1
        XCTAssertFalse(engine.checkRestoreIfWrongSpelling(HookCodeState.restoreAndStartNewSession.rawValue))
        XCTAssertEqual(engine.hBPC, 0)
        XCTAssertEqual(engine.hNCC, 0)
        XCTAssertEqual(engine.idx, 2)
        engine.stateIdx = ENGINE_MAX_BUFF + 1
        XCTAssertFalse(engine.checkRestoreIfWrongSpelling(HookCodeState.restoreAndStartNewSession.rawValue))
        XCTAssertEqual(engine.hBPC, 0)
    }

    func testNonVietnameseModeRestoresMixedLetterDigitIdentifiers() {
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
        for method: Int32 in [0, 1, 2, 3] {
            withInputType(method) {
                for spelling: Int32 in [0, 1] {
                    PHTVEngineRuntimeFacade.setCheckSpelling(spelling)
                    for raw in ["Haaland2abc", "Erling2abc", "1234Erling"] {
                        XCTAssertEqual(runtimeRenderedKeySequence(raw.map(runtimeKeyEvent) + [(KEY_SPACE, 0)]), raw + " ",
                                       "raw=\(raw), method=\(method), spell=\(spelling)")
                    }
                }
            }
        }
    }

    func testNonVietnameseModeBackspaceThenRetypePreservesRawHistory() {
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
        engineInitialize()
        feedWord("haaland")
        engineHandleEvent(eventKeyboard, stateKeyDown, KEY_DELETE, 0, 0)
        engineHandleEvent(eventKeyboard, stateKeyDown, KEY_D, 0, 0)
        engineHandleEvent(eventKeyboard, stateKeyDown, KEY_SPACE, 0, 0)
        XCTAssertTrue(isRestore(engineHookCode()))
        XCTAssertEqual(hookOutputWord(), "haaland")
        XCTAssertEqual(engineHookBackspaceCount(), 6)
        XCTAssertEqual(engineHookNewCharCount(), 7)
    }

    func testNonVietnameseModeCommitsOnTabAndReturnWithoutRestoringTwice() {
        for key in [KEY_TAB, KEY_ENTER, KEY_RETURN] {
            runWordBreakCase("haaland", expectRestore: true, autoRestoreMode: .nonVietnamese, breakKey: key)
            engineHandleEvent(eventKeyboard, stateKeyDown, KEY_SPACE, 0, 0)
            // Counts are only meaningful when the hook requests a replacement.
            XCTAssertEqual(engineHookCode(), HookCodeState.doNothing.rawValue)
        }
    }

    func testNonVietnameseModeRestoresBeforeEmailAndShiftedNumberSymbols() {
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
        for (key, symbol) in [(KEY_2, "@"), (KEY_3, "#"), (KEY_4, "$"), (KEY_5, "%"),
                              (KEY_6, "^"), (KEY_7, "&"), (KEY_8, "*")] {
            let events = "Erling".map(runtimeKeyEvent) + [(key, UInt8(1))]
            XCTAssertEqual(runtimeRenderedKeySequence(events), "Erling" + symbol, symbol)
        }
        let address = "erling".map(runtimeKeyEvent) + [(KEY_2, UInt8(1))] +
            "github".map(runtimeKeyEvent) + [(KEY_DOT, UInt8(0))] + "com".map(runtimeKeyEvent) + [(KEY_SPACE, UInt8(0))]
        XCTAssertEqual(runtimeRenderedKeySequence(address), "erling@github.com ")
    }

    func testNonVietnameseModeRetainsQuickConsonantPriority() {
        runQuickConsonantSpaceCase("fan", customEnglish: ["fan"], quickStart: true, quickEnd: false,
                                  autoRestoreMode: .nonVietnamese, expectedOutput: "phan", expectedBackspaceCount: 3)
    }

    func testNonVietnameseModeRestoresNamesAcrossLayoutsOptionsAndPunctuation() {
        let previousTable = PHTVEngineRuntimeFacade.currentCodeTable()
        defer { PHTVEngineRuntimeFacade.setCurrentCodeTable(previousTable) }
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
        let boundaries: [(UInt16, UInt8, String)] = [
            (KEY_SPACE, 0, " "), (KEY_COMMA, 0, ","), (KEY_DOT, 0, "."),
            (KEY_SLASH, 1, "?"), (KEY_1, 1, "!"), (KEY_9, 1, "("), (KEY_0, 1, ")"),
            (KEY_2, 1, "@"), (KEY_3, 1, "#"), (KEY_4, 1, "$"), (KEY_5, 1, "%"),
            (KEY_6, 1, "^"), (KEY_7, 1, "&"), (KEY_8, 1, "*"),
            (KEY_LEFT_BRACKET, 0, "["), (KEY_RIGHT_BRACKET, 0, "]")
        ]
        for method: Int32 in [0, 1, 2, 3] {
            withInputType(method) {
                for table in CodeTable.allCases {
                    PHTVEngineRuntimeFacade.setCurrentCodeTable(Int32(table.toIndex()))
                    for spelling: Int32 in [0, 1] {
                        PHTVEngineRuntimeFacade.setCheckSpelling(spelling)
                        for extended: Int32 in [0, 1] {
                            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(extended)
                            for raw in ["Erling", "Haaland", "qwrty", "terminal1234"] {
                                for (key, caps, suffix) in boundaries {
                                    let events = raw.map(runtimeKeyEvent) + [(key, caps)]
                                    XCTAssertEqual(runtimeRenderedKeySequence(events), raw + suffix,
                                                   "raw=\(raw), method=\(method), table=\(table), spell=\(spelling), extended=\(extended), boundary=\(suffix)")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func testNonVietnameseModePreservesCompletedVietnameseAcrossLayoutsAndSpellingOptions() {
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
        let cases: [(Int32, String, String)] = [
            (0, "tieengs", "tiếng"), (0, "truowngf", "trường"),
            (1, "tieng61", "tiếng"), (1, "truong72", "trường"),
            (1, "tie61ng", "tiếng"), (1, "truo72ng", "trường"),
            (2, "tieengs", "tiếng"), (3, "tieengs", "tiếng")
        ]
        for (method, raw, expected) in cases {
            withInputType(method) {
                for spelling: Int32 in [0, 1] {
                    PHTVEngineRuntimeFacade.setCheckSpelling(spelling)
                    for (key, suffix) in [(KEY_SPACE, " "), (KEY_COMMA, ","), (KEY_DOT, ".")] {
                        XCTAssertEqual(runtimeRenderedKeySequence(raw.map(runtimeKeyEvent) + [(key, 0)]), expected + suffix,
                                       "method=\(method), spell=\(spelling), raw=\(raw)")
                    }
                }
            }
        }
    }

    func testNonVietnameseModePreservesVietnameseCompositionAtEveryKeystroke() {
        let words = ["dudowjc", "dduowjc", "dduowcj", "duowcjd", "truowfng", "truowngf",
                     "thuwowngr", "nguowif", "nghieeng", "tieesng", "quyeefn"]
        for inputType: Int32 in [0, 2, 3] {
            withInputType(inputType) {
                for word in words {
                    PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(0)
                    PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(0)
                    let expectedPrefixes = (1...word.count).map { runtimeRenderedToken(String(word.prefix($0))) }
                    PHTVEngineRuntimeFacade.setAutoRestoreEnglishWord(1)
                    PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
                    PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
                    for length in 1...word.count {
                        XCTAssertEqual(runtimeRenderedToken(String(word.prefix(length))), expectedPrefixes[length - 1],
                                       "Composition changed for \(word), prefix \(length), input type \(inputType)")
                    }
                }
            }
        }
    }

    func testNonVietnameseModeKeepsCompletedVietnameseAtWordBoundaries() {
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
        for (raw, expected) in [("dudowjc", "được"), ("dduowjc", "được"), ("dduowcj", "được"),
                                ("truowfng", "trường"), ("truowngf", "trường"), ("tieesng", "tiếng")] {
            XCTAssertEqual(runtimeRenderedToken(raw), expected, raw)
            XCTAssertEqual(runtimeRenderedToken(raw + " "), expected + " ", raw)
            let events = raw.map { (keyCode(for: $0), UInt8(0)) } + [(KEY_COMMA, UInt8(0))]
            XCTAssertEqual(runtimeRenderedKeySequence(events), expected + ",", raw)
        }
    }

    func testNonVietnameseModeRestoresNamesOnlyAfterCompositionEnds() {
        PHTVEngineRuntimeFacade.setAutoRestoreEnglishWordMode(Int32(AutoRestoreEnglishMode.nonVietnamese.rawValue))
        PHTVEngineRuntimeFacade.setRestoreIfWrongSpelling(1)
        for raw in ["Erling", "Haaland", "qwrty"] {
            let events = raw.map { runtimeKeyEvent(for: $0) }
            for separator in [KEY_SPACE, KEY_COMMA, KEY_DOT] {
                let suffix = separator == KEY_SPACE ? " " : separator == KEY_COMMA ? "," : "."
                XCTAssertEqual(runtimeRenderedKeySequence(events + [(separator, UInt8(0))]), raw + suffix)
            }
        }
        XCTAssertEqual(runtimeRenderedToken("dudowjc truowfng tieesng "), "được trường tiếng ")
    }

    func testNoobRestoresOnSpace() {
        // "noob" in Telex produces "nôb" (oo→ô). "noob" is in the English dictionary.
        runSpaceCase("noob", customEnglish: ["noob"], expectRestore: true)
    }

    func testBootRestoresOnSpace() {
        // "bôt" and "dât" lack the tone their endings ask for, so they are not Vietnamese.
        runSpaceCase("boot", expectRestore: true)
    }

    func testDataRestoresOnSpaceAndComma() {
        runSpaceCase("data", expectRestore: true)
        runWordBreakCase("data", expectRestore: true, breakKey: KEY_COMMA)
    }

    func testNoobRestoresOnComma() {
        // "noob" is in the English dictionary; must restore on comma via main detection path.
        runWordBreakCase("noob", customEnglish: ["noob"], expectRestore: true, breakKey: KEY_COMMA)
    }

    func testGoodnotesRestoresOnSpace() {
        // "goodnotes" comes from the categorized modern tech source file and must remain restorable.
        runSpaceCase("goodnotes", customEnglish: ["goodnotes"], expectRestore: true)
    }

    func testGoodnotesRestoresOnComma() {
        // The same curated source should continue to work across word-break paths.
        runWordBreakCase("goodnotes", customEnglish: ["goodnotes"], expectRestore: true, breakKey: KEY_COMMA)
    }

    /// Nothing to restore: the word is on screen as it was typed.
    func testAlnumInt1234IsLeftAloneInNonVietnameseMode() {
        runSpaceCase("int1234", customEnglish: ["int"], expectRestore: false, autoRestoreMode: .nonVietnamese)
        runWordBreakCase("int1234", customEnglish: ["int"], expectRestore: false, autoRestoreMode: .nonVietnamese)
    }

    func testUnknownNonEnglishWordRestoresOnlyInNonVietnameseMode() {
        runSpaceCase("qwrty", expectRestore: true, autoRestoreMode: .nonVietnamese)
        runSpaceCase("qwrty", expectRestore: false, autoRestoreMode: .englishOnly)
    }

    func testNonVietnameseModeDoesNotRestoreWhenTypingWordAlreadyBecomesEnglishOnSpace() {
        runSpaceCase("offfice", customEnglish: ["offfice"], expectRestore: false, autoRestoreMode: .nonVietnamese)
    }

    func testNonVietnameseModeDoesNotRestoreWhenTypingWordAlreadyBecomesEnglishOnComma() {
        runWordBreakCase("offfice", customEnglish: ["offfice"], expectRestore: false, autoRestoreMode: .nonVietnamese, breakKey: KEY_COMMA)
    }

    func testAllowConsonantDoesNotBlockEnglishRestoreForExtendedInitialOnSpace() {
        runSpaceCase("zoom", customEnglish: ["zoom"], expectRestore: true, allowConsonantZFWJ: true)
        runSpaceCase("zoom", customEnglish: ["zoom"], expectRestore: true, allowConsonantZFWJ: false)
    }

    func testAllowConsonantDoesNotBlockEnglishRestoreForExtendedInitialOnComma() {
        runWordBreakCase("zoom", customEnglish: ["zoom"], expectRestore: true,
                         allowConsonantZFWJ: true, breakKey: KEY_COMMA)
        runWordBreakCase("zoom", customEnglish: ["zoom"], expectRestore: true,
                         allowConsonantZFWJ: false, breakKey: KEY_COMMA)
    }

    func testNonVietnameseModeRespectsAllowedExtendedInitialOnSpace() {
        runSpaceCase("zoom", customEnglish: ["zoom"], expectRestore: false, autoRestoreMode: .nonVietnamese, allowConsonantZFWJ: true)
        runSpaceCase("zoom", customEnglish: ["zoom"], expectRestore: true, autoRestoreMode: .nonVietnamese, allowConsonantZFWJ: false)
    }

    func testNonVietnameseModeRespectsAllowedExtendedInitialOnComma() {
        runWordBreakCase("zoom", customEnglish: ["zoom"], expectRestore: false, autoRestoreMode: .nonVietnamese,
                         allowConsonantZFWJ: true, breakKey: KEY_COMMA)
        runWordBreakCase("zoom", customEnglish: ["zoom"], expectRestore: true, autoRestoreMode: .nonVietnamese,
                         allowConsonantZFWJ: false, breakKey: KEY_COMMA)
    }

    func testIssue160ForDoesNotRestoreOnSpaceWhenAllowConsonantIsDisabledInEnglishMode() {
        runSpaceCase("for", customEnglish: ["for"], expectRestore: false, allowConsonantZFWJ: false)
    }

    func testIssue160ForRestoresOnSpaceWhenAllowConsonantIsDisabledInNonVietnameseMode() {
        runSpaceCase("for", customEnglish: ["for"], expectRestore: true, autoRestoreMode: .nonVietnamese, allowConsonantZFWJ: false)
    }

    func testIssue160ForDoesNotRestoreOnCommaWhenAllowConsonantIsDisabledInEnglishMode() {
        runWordBreakCase("for", customEnglish: ["for"], expectRestore: false, allowConsonantZFWJ: false, breakKey: KEY_COMMA)
    }

    func testIssue160ForRestoresOnCommaWhenAllowConsonantIsDisabledInNonVietnameseMode() {
        runWordBreakCase("for", customEnglish: ["for"], expectRestore: true, autoRestoreMode: .nonVietnamese, allowConsonantZFWJ: false, breakKey: KEY_COMMA)
    }

    func testNonVietnameseModeKeepsAllowedFInitialOnSpace() {
        runSpaceCase("for", customEnglish: ["for"], expectRestore: false, autoRestoreMode: .nonVietnamese, allowConsonantZFWJ: true)
    }

    func testNonVietnameseModeKeepsAllowedFInitialOnComma() {
        runWordBreakCase("for", customEnglish: ["for"], expectRestore: false, autoRestoreMode: .nonVietnamese, allowConsonantZFWJ: true, breakKey: KEY_COMMA)
    }

    func testIssue160DetectorRecognizesForAsEnglishWord() {
        setCustomEnglishWords(["for"])
        defer { setCustomEnglishWords([]) }
        let keyStates = detectorKeyStates(for: "for")
        let isEnglish = keyStates.withUnsafeBufferPointer {
            phtvDetectorIsEnglishWordFromKeyStates($0.baseAddress, Int32($0.count))
        }
        XCTAssertEqual(isEnglish, 1)
    }

    func testDetectorRecognizesConfiguredAcronymsAndModelNamesAsEnglishWords() {
        let curated = ["hcmus", "huflit", "qwen", "ueh", "rmit"]
        setCustomEnglishWords(curated)
        defer { setCustomEnglishWords([]) }
        for token in curated {
            let keyStates = detectorKeyStates(for: token)
            let isEnglish = keyStates.withUnsafeBufferPointer {
                phtvDetectorIsEnglishWordFromKeyStates($0.baseAddress, Int32($0.count))
            }
            XCTAssertEqual(isEnglish, 1, "Expected detector to include \(token)")
        }
    }

    func testCuratedAcronymsAndModelNamesHaveExpectedWordBreakBehavior() {
        let curated = ["hcmus", "huflit", "qwen", "ueh", "rmit"]
        runSpaceCase("qwen", customEnglish: curated, expectRestore: true)
        runWordBreakCase("qwen", customEnglish: curated, expectRestore: true, breakKey: KEY_COMMA)
        runWordBreakCase("hcmus", customEnglish: curated, expectRestore: false, breakKey: KEY_COMMA)
        runWordBreakCase("huflit", customEnglish: curated, expectRestore: true, breakKey: KEY_DOT)
    }

    func testIssue160DetectorShouldRestoreForWhenAllowConsonantIsDisabled() {
        setCustomEnglishWords(["for"])
        defer { setCustomEnglishWords([]) }
        let savedAllowConsonantZFWJ = PHTVEngineRuntimeFacade.allowConsonantZFWJ()
        let savedQuickStart = PHTVEngineRuntimeFacade.quickStartConsonant()
        defer {
            PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(savedAllowConsonantZFWJ)
            PHTVEngineRuntimeFacade.setQuickStartConsonant(savedQuickStart)
        }

        PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(0)
        PHTVEngineRuntimeFacade.setQuickStartConsonant(0)

        let keyStates = detectorKeyStates(for: "for")
        let shouldRestore = keyStates.withUnsafeBufferPointer {
            phtvDetectorShouldRestoreEnglishWord($0.baseAddress, Int32($0.count))
        }
        XCTAssertEqual(shouldRestore, 1)
    }

    func testIssue160FastRestoresOnSpaceWhenAllowConsonantIsEnabled() {
        runSpaceCase("fast", customEnglish: ["fast"], expectRestore: true, allowConsonantZFWJ: true)
    }

    func testIssue160FixDoesNotRestoreOnCommaWhenAllowConsonantIsDisabled() {
        runWordBreakCase("fix", customEnglish: ["fix"], expectRestore: false, allowConsonantZFWJ: false, breakKey: KEY_COMMA)
    }

    func testNonVietnameseModeKeepsVietnameseDictionaryWord() {
        setCustomVietnameseWords(["xin"])
        defer { setCustomEnglishWords([]) }
        runSpaceCase("xin", expectRestore: false, autoRestoreMode: .nonVietnamese)
    }

    func testHoomDoesNotRestoreOnSpace() {
        runSpaceCase("hoom", expectRestore: false)
    }

    func testHoomDoesNotRestoreOnComma() {
        runWordBreakCase("hoom", expectRestore: false, breakKey: KEY_COMMA)
    }

    func testHoomProducesHom() {
        XCTAssertEqual(renderedToken("hoom"), "hôm")
    }

    func testHomoDoesNotRestoreOnSpace() {
        runSpaceCase("homo", expectRestore: false)
    }

    func testHomoDoesNotRestoreOnComma() {
        runWordBreakCase("homo", expectRestore: false, breakKey: KEY_COMMA)
    }

    func testHomoProducesHom() {
        XCTAssertEqual(renderedToken("homo"), "hôm")
    }

    // MARK: - Issue #135: Telex Vietnamese words must not auto-restore as English on space

    func testDakLakVariantDawksDoesNotRestoreOnSpace() {
        runSpaceCase("dawks", expectRestore: false)
    }

    func testDakLakVariantDawksProducesMarkedSyllable() {
        XCTAssertEqual(renderedToken("dawks"), "dắk")
    }

    func testDakLakVariantDawskDoesNotRestoreOnSpace() {
        runSpaceCase("dawsk", expectRestore: false)
    }

    func testDakLakVariantDaswkDoesNotRestoreOnSpace() {
        runSpaceCase("daswk", expectRestore: false)
    }

    func testDakLakVariantLawksDoesNotRestoreOnSpace() {
        runSpaceCase("lawks", expectRestore: false)
    }

    func testDakLakVariantLawksProducesMarkedSyllable() {
        XCTAssertEqual(renderedToken("lawks"), "lắk")
    }

    func testDakLakVariantLawskDoesNotRestoreOnSpace() {
        runSpaceCase("lawsk", expectRestore: false)
    }

    func testDakLakVariantLaswkDoesNotRestoreOnSpace() {
        runSpaceCase("laswk", expectRestore: false)
    }

    // MARK: - sips/sisp → síp conflict (#issue)

    func testSipsDoesNotRestoreOnSpace() {
        runSpaceCase("sips", expectRestore: false)
    }

    func testWafDoesNotRestoreOnSpace() {
        runSpaceCase("waf", expectRestore: false)
    }

    func testWafDoesNotRestoreOnComma() {
        runWordBreakCase("waf", expectRestore: false, breakKey: KEY_COMMA)
    }

    func testTreenDoesNotRestoreOnSpace() {
        runSpaceCase("treen", expectRestore: false)
    }

    func testTreenProducesTrenWithCircumflex() {
        XCTAssertEqual(renderedToken("treen"), "trên")
    }

    func testKeetsProducesKetWithCircumflexAndAcute() {
        for inputType in [Int32(0), Int32(2), Int32(3)] {
            withInputType(inputType) {
                XCTAssertEqual(renderedToken("keets"), "kết", "\(inputType):keets")
                XCTAssertEqual(runtimeRenderedToken("keets"), "kết", "\(inputType):keets")
            }
        }
    }

    func testNooisProducesNoiWithCircumflexAndAcute() {
        XCTAssertEqual(renderedToken("noois"), "nối")
        XCTAssertEqual(runtimeRenderedToken("noois"), "nối")
    }

    func testRepeatedToneKeyAfterTripleEFamilyCancelsToRawTail() {
        XCTAssertEqual(renderedToken("treeerr"), "treer")
        XCTAssertEqual(runtimeRenderedToken("treeerr"), "treer")
    }

    func testDifferentToneKeyAfterTripleEFamilyReplacesExistingTone() {
        XCTAssertEqual(renderedToken("treeerx"), "trẽe")
        XCTAssertEqual(runtimeRenderedToken("treeerx"), "trẽe")
    }

    func testGheesProducesGheAcrossTelexFamilies() {
        XCTAssertEqual(renderedToken("ghees"), "ghế")
        XCTAssertEqual(runtimeRenderedToken("ghees"), "ghế")

        withInputType(2) {
            XCTAssertEqual(renderedToken("ghees"), "ghế")
            XCTAssertEqual(runtimeRenderedToken("ghees"), "ghế")
        }

        withInputType(3) {
            XCTAssertEqual(renderedToken("ghees"), "ghế")
            XCTAssertEqual(runtimeRenderedToken("ghees"), "ghế")
        }
    }

    func testBaasmProducesBamAcrossTelexFamilies() {
        XCTAssertEqual(renderedToken("baasm"), "bấm")
        XCTAssertEqual(runtimeRenderedToken("baasm"), "bấm")

        withInputType(2) {
            XCTAssertEqual(renderedToken("baasm"), "bấm")
            XCTAssertEqual(runtimeRenderedToken("baasm"), "bấm")
        }

        withInputType(3) {
            XCTAssertEqual(renderedToken("baasm"), "bấm")
            XCTAssertEqual(runtimeRenderedToken("baasm"), "bấm")
        }
    }

    func testShortOFamilyToneAfterShapeMatchesAcrossTelexFamilies() {
        let cases = [
            ("coos", "cố"),
            ("coof", "cồ"),
            ("coor", "cổ"),
            ("coox", "cỗ"),
            ("cooj", "cộ")
        ]

        for inputType in [Int32(0), Int32(2), Int32(3)] {
            withInputType(inputType) {
                for (input, expected) in cases {
                    XCTAssertEqual(renderedToken(input), expected, "\(inputType):\(input)")
                    XCTAssertEqual(runtimeRenderedToken(input), expected, "\(inputType):\(input)")
                }
            }
        }
    }

    func testShortEFamilyToneAfterShapeMatchesAcrossTelexFamilies() {
        let cases = [
            ("tees", "tế"),
            ("teef", "tề"),
            ("teer", "tể"),
            ("teex", "tễ"),
            ("teej", "tệ"),
            ("keets", "kết")
        ]

        for inputType in [Int32(0), Int32(2), Int32(3)] {
            withInputType(inputType) {
                for (input, expected) in cases {
                    XCTAssertEqual(renderedToken(input), expected, "\(inputType):\(input)")
                    XCTAssertEqual(runtimeRenderedToken(input), expected, "\(inputType):\(input)")
                }
            }
        }
    }

    func testCommonTerminalPhraseSyllablesRenderInRuntimeOrder() {
        let cases = [
            ("chaof", "chào"),
            ("muwngf", "mừng"),
            ("cacs", "các"),
            ("banj", "bạn"),
            ("ddax", "đã"),
            ("ddeens", "đến"),
            ("vowsi", "với"),
            ("vieetj", "việt")
        ]

        for (input, expected) in cases {
            XCTAssertEqual(renderedToken(input), expected, input)
            XCTAssertEqual(runtimeRenderedToken(input), expected, input)
        }
    }

    func testTheemProducesThemWithCircumflex() {
        XCTAssertEqual(renderedToken("theem"), "thêm")
    }

    func testTheseUsesStandardTelexToneBeforeShapeOrdering() {
        XCTAssertEqual(renderedToken("these"), "thế")
    }

    func testEFamilyToneBeforeShapeMatchesStandardTelexAcrossToneKeys() {
        XCTAssertEqual(renderedToken("these"), renderedToken("thees"))
        XCTAssertEqual(renderedToken("thefe"), renderedToken("theef"))
        XCTAssertEqual(renderedToken("there"), renderedToken("theer"))
        XCTAssertEqual(renderedToken("thexe"), renderedToken("theex"))
        XCTAssertEqual(renderedToken("theje"), renderedToken("theej"))
    }

    func testAFamilyToneBeforeShapeMatchesStandardTelexAcrossToneKeys() {
        XCTAssertEqual(renderedToken("casa"), renderedToken("caas"))
        XCTAssertEqual(renderedToken("cafa"), renderedToken("caaf"))
        XCTAssertEqual(renderedToken("cara"), renderedToken("caar"))
        XCTAssertEqual(renderedToken("caxa"), renderedToken("caax"))
        XCTAssertEqual(renderedToken("caja"), renderedToken("caaj"))
    }

    func testOFamilyToneBeforeShapeMatchesStandardTelexAcrossToneKeys() {
        XCTAssertEqual(renderedToken("oso"), renderedToken("oos"))
        XCTAssertEqual(renderedToken("ofo"), renderedToken("oof"))
        XCTAssertEqual(renderedToken("oro"), renderedToken("oor"))
        XCTAssertEqual(renderedToken("oxo"), renderedToken("oox"))
        XCTAssertEqual(renderedToken("ojo"), renderedToken("ooj"))
    }

    func testAWFamilyToneBeforeShapeMatchesStandardTelexAcrossToneKeys() {
        XCTAssertEqual(renderedToken("asw"), renderedToken("aws"))
        XCTAssertEqual(renderedToken("afw"), renderedToken("awf"))
        XCTAssertEqual(renderedToken("arw"), renderedToken("awr"))
        XCTAssertEqual(renderedToken("axw"), renderedToken("awx"))
        XCTAssertEqual(renderedToken("ajw"), renderedToken("awj"))
    }

    func testOWFamilyToneBeforeShapeMatchesStandardTelexAcrossToneKeys() {
        XCTAssertEqual(renderedToken("osw"), renderedToken("ows"))
        XCTAssertEqual(renderedToken("ofw"), renderedToken("owf"))
        XCTAssertEqual(renderedToken("orw"), renderedToken("owr"))
        XCTAssertEqual(renderedToken("oxw"), renderedToken("owx"))
        XCTAssertEqual(renderedToken("ojw"), renderedToken("owj"))
    }

    func testUWFamilyToneBeforeShapeMatchesStandardTelexAcrossToneKeys() {
        XCTAssertEqual(renderedToken("usw"), renderedToken("uws"))
        XCTAssertEqual(renderedToken("ufw"), renderedToken("uwf"))
        XCTAssertEqual(renderedToken("urw"), renderedToken("uwr"))
        XCTAssertEqual(renderedToken("uxw"), renderedToken("uwx"))
        XCTAssertEqual(renderedToken("ujw"), renderedToken("uwj"))
    }

    func testUOWFamilyToneBeforeShapeMatchesStandardTelexAcrossToneKeys() {
        XCTAssertEqual(renderedToken("uosw"), renderedToken("uows"))
        XCTAssertEqual(renderedToken("uofw"), renderedToken("uowf"))
        XCTAssertEqual(renderedToken("uorw"), renderedToken("uowr"))
        XCTAssertEqual(renderedToken("uoxw"), renderedToken("uowx"))
        XCTAssertEqual(renderedToken("uojw"), renderedToken("uowj"))
    }

    func testUYEEFamilyToneBeforeShapeMatchesStandardTelexAcrossToneKeys() {
        XCTAssertEqual(renderedToken("uyese"), renderedToken("uyees"))
        XCTAssertEqual(renderedToken("uyefe"), renderedToken("uyeef"))
        XCTAssertEqual(renderedToken("uyere"), renderedToken("uyeer"))
        XCTAssertEqual(renderedToken("uyexe"), renderedToken("uyeex"))
        XCTAssertEqual(renderedToken("uyeje"), renderedToken("uyeej"))
    }

    func testRepeatedToneKeyOnInvalidMarkedWordCancelsToneInsteadOfAppendingRawKey() {
        XCTAssertEqual(renderedToken("porr"), "por")
    }

    func testRuntimeRepeatedToneKeyOnInvalidMarkedWordCancelsToneInsteadOfAppendingRawKey() {
        XCTAssertEqual(runtimeRenderedToken("porr"), "por")
    }

    func testDungAppliesAcuteToneBeforeFinalNg() {
        XCTAssertEqual(renderedToken("ddusng"), "đúng")
    }

    func testRuntimeDungAppliesAcuteToneBeforeFinalNg() {
        XCTAssertEqual(runtimeRenderedToken("ddusng"), "đúng")
    }

    func testDungKeepsToneWhenEnglishConflictDetectorMatchesRawPrefix() {
        setCustomEnglishWords(["ddus"])
        XCTAssertEqual(renderedToken("ddusng"), "đúng")
    }

    func testDZInitialSupportsTelexToneMarks() {
        XCTAssertEqual(renderedToken("dzui"), "dzui")
        XCTAssertEqual(renderedToken("dzer"), "dzẻ")
        XCTAssertEqual(renderedToken("dzaayj"), "dzậy")

        let originalAllowConsonantZFWJ = PHTVEngineRuntimeFacade.allowConsonantZFWJ()
        PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(0)
        defer { PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(originalAllowConsonantZFWJ) }
        XCTAssertEqual(renderedToken("dzer"), "dzer")
    }

    func testDZInitialWorksAcrossWords() {
        XCTAssertEqual(runtimeRenderedToken("dzui dzer sao dzaayj"), "dzui dzẻ sao dzậy")
    }

    func testVNIHauToMarkKeysWorkAtTheEndOfWords() {
        withInputType(VKeyInputType.vni.rawValue) {
            XCTAssertEqual(renderedToken("dang9"), "đang")
            XCTAssertEqual(renderedToken("di9"), "đi")
            XCTAssertEqual(renderedToken("an8"), "ăn")
            XCTAssertEqual(renderedToken("ha3"), "hả")
            XCTAssertEqual(renderedToken("duoc975"), "được")
            XCTAssertEqual(
                runtimeRenderedToken("dang9 di9 an8 ha3"),
                "đang đi ăn hả"
            )
        }
    }

    // MARK: - Issue #224: repeated VNI tone keys in TeXstudio

    func testIssue224UppercaseTildeCancellationEmitsTheBaseAndLiteralToneKey() {
        let savedCodeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        PHTVEngineRuntimeFacade.setCurrentCodeTable(Int32(CodeTable.unicode.toIndex()))
        defer { PHTVEngineRuntimeFacade.setCurrentCodeTable(savedCodeTable) }

        withInputType(VKeyInputType.vni.rawValue) {
            XCTAssertEqual(runtimeRenderedKeySequence("A4".map(runtimeKeyEvent)), "Ã")
            XCTAssertEqual(engineHookCode(), HookCodeState.willProcess.rawValue)
            XCTAssertEqual(engineHookBackspaceCount(), 1)
            XCTAssertEqual(engineHookNewCharCount(), 1)
            XCTAssertEqual(hookOutputWord(), "Ã")

            // A repeated tone key cancels the tone. The restore signal owns
            // both the base letter and the literal trigger key in the output.
            engineHandleEvent(eventKeyboard, stateKeyDown, KEY_4, 0, 0)
            XCTAssertEqual(engineHookCode(), HookCodeState.restore.rawValue)
            XCTAssertEqual(engineHookBackspaceCount(), 1)
            XCTAssertEqual(engineHookNewCharCount(), 1)
            XCTAssertEqual(hookOutputWord(), "A")
            XCTAssertEqual(runtimeEmittedWord(for: KEY_4), "A4")
            XCTAssertEqual(runtimeRenderedKeySequence("A44".map(runtimeKeyEvent)), "A4")
        }
    }

    func testIssue224RepeatedVNIToneKeysPreserveLowercaseAndUppercaseBaseLetters() {
        let savedCodeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        PHTVEngineRuntimeFacade.setCurrentCodeTable(Int32(CodeTable.unicode.toIndex()))
        defer { PHTVEngineRuntimeFacade.setCurrentCodeTable(savedCodeTable) }

        withInputType(VKeyInputType.vni.rawValue) {
            let tones: [(key: Character, lowercase: String)] = [
                ("1", "á"), ("2", "à"), ("3", "ả"), ("4", "ã"), ("5", "ạ")
            ]
            for base in ["a", "A"] {
                for tone in tones {
                    let markedKeys = base + String(tone.key)
                    let markedOutput = base == "A" ? tone.lowercase.uppercased() : tone.lowercase
                    XCTAssertEqual(
                        runtimeRenderedKeySequence(markedKeys.map(runtimeKeyEvent)),
                        markedOutput,
                        markedKeys
                    )
                    XCTAssertEqual(engineHookBackspaceCount(), 1, markedKeys)

                    let cancelledKeys = markedKeys + String(tone.key)
                    XCTAssertEqual(
                        runtimeRenderedKeySequence(cancelledKeys.map(runtimeKeyEvent)),
                        markedKeys,
                        cancelledKeys
                    )
                    // Check the unsanitized hook counts: the rendering helper
                    // clamps deletion to its buffer and could hide an over-delete.
                    XCTAssertEqual(engineHookBackspaceCount(), 1, cancelledKeys)
                    XCTAssertEqual(engineHookNewCharCount(), 1, cancelledKeys)
                    XCTAssertEqual(hookOutputWord(), base, cancelledKeys)
                    XCTAssertEqual(
                        runtimeEmittedWord(for: keyCode(for: tone.key)),
                        markedKeys,
                        cancelledKeys
                    )
                }
            }
        }
    }

    func testIssue224TypingAfterCancelledVNITonesPreservesEarlierText() {
        let savedCodeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        PHTVEngineRuntimeFacade.setCurrentCodeTable(Int32(CodeTable.unicode.toIndex()))
        defer { PHTVEngineRuntimeFacade.setCurrentCodeTable(savedCodeTable) }

        withInputType(VKeyInputType.vni.rawValue) {
            for base in ["a", "A"] {
                for tone in "12345" {
                    let cancelledKeys = base + String(repeating: String(tone), count: 2)
                    let prefix = "prefix " + base + String(tone)
                    let keys = "prefix " + cancelledKeys + " a1"
                    XCTAssertEqual(
                        runtimeRenderedKeySequence(keys.map(runtimeKeyEvent)),
                        prefix + " á",
                        keys
                    )
                    XCTAssertEqual(engineHookBackspaceCount(), 1, keys)
                    XCTAssertEqual(hookOutputWord(), "á", keys)
                }
            }

            XCTAssertEqual(
                runtimeRenderedKeySequence("prefix A44 a11 a22 a33 a44 a55".map(runtimeKeyEvent)),
                "prefix A4 a1 a2 a3 a4 a5"
            )
        }
    }

    func testRuntimeDungKeepsToneWhenEnglishConflictDetectorMatchesRawPrefix() {
        setCustomEnglishWords(["ddus"])
        XCTAssertEqual(runtimeRenderedToken("ddusng"), "đúng")
    }

    func testTheemDoesNotRestoreOnSpace() {
        runSpaceCase("theem", expectRestore: false)
    }

    func testSispDoesNotRestoreOnSpace() {
        runSpaceCase("sisp", expectRestore: false)
    }

    func testSipsProducesMarkedSyllable() {
        XCTAssertEqual(renderedToken("sips"), "síp")
    }

    func testWafProducesMarkedUa() {
        XCTAssertEqual(renderedToken("waf"), "ừa")
    }

    func testQwenProducesTelexTransformedTypingBeforeRestore() {
        XCTAssertEqual(renderedToken("qwen"), "qưen")
    }

    func testWuProducesUu() {
        XCTAssertEqual(renderedToken("wu"), "ưu")
    }

    func testWuDoesNotRestoreOnSpace() {
        runSpaceCase("wu", expectRestore: false)
    }

    func testWuDoesNotRestoreOnComma() {
        runWordBreakCase("wu", expectRestore: false, breakKey: KEY_COMMA)
    }

    func testIssue165EngineerStaysEnglishWhileTypingInSimpleTelex1() {
        setCustomEnglishWords(["engineer"])
        defer { setCustomEnglishWords([]) }
        withInputType(2) {
            XCTAssertEqual(renderedToken("engineer"), "engineer")
        }
    }

    func testIssue165EngineerDoesNotRestoreOnSpaceInSimpleTelex1() {
        withInputType(2) {
            runSpaceCase("engineer", customEnglish: ["engineer"], expectRestore: false)
        }
    }

    func testIssue165EngineerDoesNotRestoreOnCommaInSimpleTelex1() {
        withInputType(2) {
            runWordBreakCase("engineer", customEnglish: ["engineer"], expectRestore: false, breakKey: KEY_COMMA)
        }
    }

    // MARK: - Simple Telex double-vowel conflicts follow Telex Vietnamese-first precedence

    func testIssue175CareerMatchesStandardTelexAcrossSimpleTelexFamilies() {
        let expectedRendered = withInputType(0) { renderedToken("career") }
        let expectedRuntime = withInputType(0) { runtimeRenderedToken("career") }

        for inputType in [Int32(2), Int32(3)] {
            withInputType(inputType) {
                XCTAssertEqual(renderedToken("career"), expectedRendered, "\(inputType):career")
                XCTAssertEqual(runtimeRenderedToken("career"), expectedRuntime, "\(inputType):career")
            }
        }
    }

    func testIssue175RepeatedToneKeyAfterCareerMatchesStandardTelexAcrossSimpleTelexFamilies() {
        let expectedRendered = withInputType(0) { renderedToken("careerr") }
        let expectedRuntime = withInputType(0) { runtimeRenderedToken("careerr") }

        for inputType in [Int32(2), Int32(3)] {
            withInputType(inputType) {
                XCTAssertEqual(renderedToken("careerr"), expectedRendered, "\(inputType):careerr")
                XCTAssertEqual(runtimeRenderedToken("careerr"), expectedRuntime, "\(inputType):careerr")
            }
        }
    }

    func testIssue175BeefPrefersVietnameseAcrossTelexFamilies() {
        for inputType in [Int32(0), Int32(2), Int32(3)] {
            withInputType(inputType) {
                XCTAssertEqual(renderedToken("beef"), "bề", "\(inputType):beef")
                XCTAssertEqual(runtimeRenderedToken("beef"), "bề", "\(inputType):beef")
            }
        }
    }

    func testIssue175RepeatedToneKeyAfterBeefMatchesStandardTelexAcrossTelexFamilies() {
        let expectedRendered = withInputType(0) { renderedToken("beeff") }
        let expectedRuntime = withInputType(0) { runtimeRenderedToken("beeff") }

        for inputType in [Int32(0), Int32(2), Int32(3)] {
            withInputType(inputType) {
                XCTAssertEqual(renderedToken("beeff"), expectedRendered, "\(inputType):beeff")
                XCTAssertEqual(runtimeRenderedToken("beeff"), expectedRuntime, "\(inputType):beeff")
            }
        }
    }

    func testSispProducesMarkedSyllable() {
        XCTAssertEqual(renderedToken("sisp"), "síp")
    }

    // MARK: - Issue #98: elongated vowels must preserve existing Vietnamese marks

    func testElongatedAcuteAAppendsRawVowels() {
        XCTAssertEqual(renderedToken("asaa"), "áaa")
    }

    func testElongatedAcuteEAfterNhePreservesMarkPlacement() {
        XCTAssertEqual(renderedToken("nhesee"), "nhéee")
    }

    func testMarkedODoubleKeyFollowsLegacyTelexCycle() {
        XCTAssertEqual(renderedToken("ojo"), "ộ")
        XCTAssertEqual(runtimeRenderedToken("ojo"), "ộ")
    }

    func testMarkedODoubleKeyThenReleaseHatAddsRawTail() {
        XCTAssertEqual(renderedToken("ojoo"), "ọo")
        XCTAssertEqual(runtimeRenderedToken("ojoo"), "ọo")
    }

    func testMarkedODoubleKeyCanStillStretchAfterLegacyCycle() {
        XCTAssertEqual(renderedToken("ojooo"), "ọoo")
        XCTAssertEqual(runtimeRenderedToken("ojooo"), "ọoo")
    }

    func testRuntimeElongatedAndMarkedVowelsKeepVisibleOutput() {
        XCTAssertEqual(runtimeRenderedToken("asaa"), "áaa")
        XCTAssertEqual(runtimeRenderedToken("nhesee"), "nhéee")
        XCTAssertEqual(runtimeRenderedToken("ooso"), "óo")
    }

    func testTrailingACycleAfterEarlierMarkedVowelKeepsOriginalTonePlacement() {
        XCTAssertEqual(renderedToken("curaa"), "củâ")
        XCTAssertEqual(renderedToken("curaaa"), "củaa")
    }

    func testPlainTelexEEEEKeepsLegacyRawOutput() {
        XCTAssertEqual(renderedToken("theee"), "thee")
    }

    func testPlainTelexOOOOKeepsLegacyRawOutput() {
        XCTAssertEqual(renderedToken("cooo"), "coo")
    }

    func testElongatedOiWithToneAfterStretchKeepsToneOnOriginalVowel() {
        XCTAssertEqual(renderedToken("choiiiif"), "chòiiii")
    }

    func testElongatedOiWithToneBeforeStretchKeepsToneOnOriginalVowel() {
        XCTAssertEqual(renderedToken("choifiii"), "chòiiii")
    }

    // MARK: - Bug fix: initial consonant must not be consumed as a tone marker

    func testSaiRendersAsPlainSai() {
        // "s" is an initial consonant here, NOT a tone marker; no vowel precedes it.
        XCTAssertEqual(renderedToken("sai"), "sai")
        XCTAssertEqual(runtimeRenderedToken("sai"), "sai")
    }

    func testSaoRendersAsPlainSao() {
        XCTAssertEqual(renderedToken("sao"), "sao")
        XCTAssertEqual(runtimeRenderedToken("sao"), "sao")
    }

    func testFanRendersAsPlainFan() {
        // "f" (grave marker) at position 0 must not be eaten as tone.
        XCTAssertEqual(renderedToken("fan"), "fan")
        XCTAssertEqual(runtimeRenderedToken("fan"), "fan")
    }

    func testRumRendersAsPlainRum() {
        // "r" (hook marker) at position 0 must not be eaten as tone.
        XCTAssertEqual(renderedToken("rum"), "rum")
        XCTAssertEqual(runtimeRenderedToken("rum"), "rum")
    }

    func testXinRendersAsPlainXin() {
        // "x" (tilde marker) at position 0 must not be eaten as tone.
        XCTAssertEqual(renderedToken("xin"), "xin")
        XCTAssertEqual(runtimeRenderedToken("xin"), "xin")
    }

    func testJamRendersAsPlainJam() {
        // "j" (dot marker) at position 0 must not be eaten as tone.
        XCTAssertEqual(renderedToken("jam"), "jam")
        XCTAssertEqual(runtimeRenderedToken("jam"), "jam")
    }

    func testZapRendersAsPlainZap() {
        // "z" (clear marker) at position 0 must not be consumed as a clear-tone command.
        XCTAssertEqual(renderedToken("zap"), "zap")
        XCTAssertEqual(runtimeRenderedToken("zap"), "zap")
    }

    // MARK: - Bug fix: diphthong tone placement – "ươ" cluster

    func testHuowsngProducesHuong() {
        // "huowsng" → uo+w = ươ, s = sắc; tone must land on ơ, not ư.
        XCTAssertEqual(renderedToken("huowsng"), "hướng")
        XCTAssertEqual(runtimeRenderedToken("huowsng"), "hướng")
    }

    func testBuowscProducesBuoc() {
        // "buowsc" → b + uo+w(=ươ) + s(=acute) + c; tone lands on ơ → "bước".
        XCTAssertEqual(renderedToken("buowsc"), "bước")
        XCTAssertEqual(runtimeRenderedToken("buowsc"), "bước")
    }

    func testTuowsngProducesTuong() {
        // "tuowsng" → tướng; tone (s) should be placed on ơ.
        XCTAssertEqual(renderedToken("tuowsng"), "tướng")
        XCTAssertEqual(runtimeRenderedToken("tuowsng"), "tướng")
    }

    func testMuowfngProducesMuong() {
        // "muowfng" → mường; tone (f=grave) on ơ.
        XCTAssertEqual(renderedToken("muowfng"), "mường")
        XCTAssertEqual(runtimeRenderedToken("muowfng"), "mường")
    }

    // MARK: - Regression: Spelling check buffer boundary crash (Index out of range at idx == 32)

    func testSpellingCheckAtBufferBoundaryDoesNotCrash() {
        engineInitialize()
        // Enable spell checking to exercise checkSpelling() on every key insertion
        let savedSpell = PHTVEngineRuntimeFacade.checkSpelling()
        PHTVEngineRuntimeFacade.setCheckSpelling(1)
        defer { PHTVEngineRuntimeFacade.setCheckSpelling(savedSpell) }

        // Type 32 consecutive unmatched consonants (fills buffer to ENGINE_MAX_BUFF = 32)
        let thirtyTwoConsonants = String(repeating: "j", count: 32)
        let result32 = runtimeRenderedToken(thirtyTwoConsonants)
        XCTAssertEqual(result32.count, 32)

        // Continue typing past 32 characters (exercises longWordHelper and shift)
        let sixtyChars = String(repeating: "j", count: 60)
        let result60 = runtimeRenderedToken(sixtyChars)
        XCTAssertEqual(result60.count, 60)

        // Type 31 consonants followed by 'q' then 'u' at boundary
        let prefix30 = String(repeating: "j", count: 30)
        let atBoundary = runtimeRenderedToken(prefix30 + "qu")
        XCTAssertEqual(atBoundary.count, 32)
    }

    func testTyping100ArbitraryCharactersDoesNotCrash() {
        engineInitialize()
        let savedSpell = PHTVEngineRuntimeFacade.checkSpelling()
        PHTVEngineRuntimeFacade.setCheckSpelling(1)
        defer { PHTVEngineRuntimeFacade.setCheckSpelling(savedSpell) }

        let arbitraryString = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#$%^&*()_+{}[]:;<>?,./"
        _ = runtimeRenderedToken(arbitraryString)
    }
}
