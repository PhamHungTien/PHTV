import CoreGraphics
import XCTest
@testable import PHTV

/// The same keys through everything between the keyboard and an app: the event
/// callback, the choices it makes for that app, and the events PHTV types.
/// Whatever the app, the text must be what the engine alone would write.
@MainActor
final class TypingPipelineTests: XCTestCase {
    private typealias Setup = TypingSimulator.Setup
    private typealias Key = TypingSimulator.Key

    /// Understands only what every text field does.
    private final class TextField {
        private(set) var units: [UInt16]
        private var selected = 0
        /// Chrome and others delete a letter together with its marks.
        private let deletesMarksWithLetter: Bool
        /// Completes what is typed with the rest of an earlier entry, selected,
        /// as address bars and spreadsheets do.
        var completes = false
        private(set) var keys: [(code: UInt16, flags: CGEventFlags)] = []
        private var keysDown: Set<UInt16> = []

        init(_ text: String, deletesMarksWithLetter: Bool = false) {
            units = Array(text.utf16)
            self.deletesMarksWithLetter = deletesMarksWithLetter
        }

        var text: String { String(decoding: units.dropLast(completes ? selected : 0), as: UTF16.self) }

        private func deleteBackward() {
            guard selected == 0 else {
                units.removeLast(selected)
                return
            }
            while deletesMarksWithLetter, let last = units.last, (0x0300...0x036F).contains(last) { units.removeLast() }
            if !units.isEmpty { units.removeLast() }
        }

        func receive(_ event: CGEvent, _ type: CGEventType) {
            let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            guard type == .keyDown else {
                keysDown.remove(code)
                return
            }
            // A key that goes down again while it is down is one that the user
            // holds: macOS shows its accents and types nothing. It can tell that
            // from what a program types on the same key.
            guard keysDown.insert(code).inserted || event.flags.contains(.madeByProgram) else { return }
            keys.append((code, event.flags))
            let isShifted = event.flags.contains(.maskShift) || event.flags.contains(.maskAlphaShift) && isLetterKey(code)
            switch code {
            case KeyCode.vKey where event.flags.contains(.maskCommand): units += Array("‹clipboard›".utf16)
            case _ where event.flags.contains(.maskCommand) || event.flags.contains(.maskControl): return
            case KEY_DELETE: deleteBackward()
            case KeyCode.leftArrow where isShifted:
                selected = min(selected + 1, units.count)
                return
            case KEY_ESC, KEY_RETURN, KEY_ENTER, KEY_TAB, KeyCode.leftArrow, KeyCode.rightArrow, 58: return
            case KEY_A, KEY_SPACE:
                // Text, or the key itself. The event of a key does not know Shift.
                var length = 0
                var typed = [UniChar](repeating: 0, count: 64)
                event.keyboardGetUnicodeString(maxStringLength: 64, actualStringLength: &length, unicodeString: &typed)
                units.removeLast(selected)
                units += isShifted && code == KEY_A ? Array("A".utf16) : Array(typed.prefix(length))
            default:
                units.removeLast(selected)
                units.append(EngineMacroKeyMap.character(for: UInt32(code) | (isShifted ? EngineBitMask.caps : 0)))
            }
            selected = 0
            // What was deleted is not offered again at once.
            if completes, code != KEY_DELETE, let last = units.last.flatMap(UnicodeScalar.init), last.properties.isAlphabetic {
                units += Array("xyz".utf16)
                selected = 3
            }
        }
    }

    private static let apps = [
        "com.apple.TextEdit", "com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "com.microsoft.edgemac",
        "com.coccoc.browser", "com.slidepad.slidepad", "com.apple.mail", "com.microsoft.Outlook", "com.microsoft.Word",
        "com.microsoft.Excel", "com.microsoft.teams2", "com.vng.zalo", "com.tinyspeck.slackmacgap", "com.hnc.Discord",
        "net.whatsapp.WhatsApp", "notion.id", "com.figma.Desktop", "com.microsoft.VSCode", "com.qoder.ide",
        "com.jetbrains.intellij", "com.sublimetext.3", "texstudio", "com.adobe.Photoshop", "com.blackmagic-design.DaVinciResolve",
        "com.apple.Spotlight", "com.raycast.macos", "com.alfredapp.Alfred", "com.apple.launchpad",
        "com.apple.Terminal", "com.mitchellh.ghostty", winport,
    ]
    /// Windows and Linux in a window of the Mac's.
    private static let winport = "com.phamhungtien.Winport.engine"

    /// For a longer search, or for other keys:
    /// TEST_RUNNER_PHTV_ROUNDS=300 TEST_RUNNER_PHTV_SEED=1 xcodebuild test …
    private static func number(_ name: String) -> UInt64? {
        ProcessInfo.processInfo.environment[name].flatMap { UInt64($0) }
    }

    private var nextPID: Int32 = 4_000_000
    /// How long PHTV kept a key, in seconds.
    private var longestHold: TimeInterval = 0
    private var restore: [() -> Void] = []

    override func setUp() async throws {
        try await super.setUp()
        typealias Runtime = PHTVEngineRuntimeFacade
        let settings = Runtime.settings
        let stepByStep = Runtime.isSendKeyStepByStepEnabled()
        restore = [
            { Runtime.setCurrentLanguage(settings.language) },
            { Runtime.setSwitchKeyStatus(settings.switchKeyStatus) },
            { Runtime.setSwitchKey2Status(settings.switchKey2Status) },
            { Runtime.setPauseKeyEnabled(settings.pauseKeyEnabled) },
            { Runtime.setPauseKey(settings.pauseKey) },
            { Runtime.setCustomEscapeKey(settings.customEscapeKey) },
            { Runtime.setOtherLanguageMode(settings.otherLanguage) },
            { Runtime.setFixRecommendBrowser(settings.fixRecommendBrowser) },
            { Runtime.setSendKeyStepByStepEnabled(stepByStep) },
            {
                Runtime.setEmojiHotkeySettings(
                    settings.enableEmojiHotkey, settings.emojiHotkeyModifiers, settings.emojiHotkeyKeyCode)
            },
        ]
        Runtime.setSwitchKeyStatus(Int32(KeyCode.noKey))
        Runtime.setSwitchKey2Status(Int32(KeyCode.noKey))
        Runtime.setEmojiHotkeySettings(0, 0, 0)
        Runtime.setPauseKeyEnabled(0)
        Runtime.setOtherLanguageMode(0)
        Runtime.setFixRecommendBrowser(1)
        TypingSimulator.loadDictionaries()
        PHTVKeyEventSenderService.initializeEventSource()
        PHTVEventCallbackService.interruptModifiers()
        // Whatever keyboard is on while the tests run.
        PHTVVietnameseInputMethodGuard.noteCurrentSource(composesVietnamese: false)
    }

    override func tearDown() async throws {
        PHTVKeyEventSenderService.testReceiver.withLockUnchecked { $0 = nil }
        PHTVFocusedPlace.testEyes.withLock { $0 = nil }
        PHTVAppContextService.invalidateFrontmostBundleCache()
        Setup().apply()
        restore.forEach { $0() }
        PHTVEngineSessionService.requestNewSessionInternal(allowUppercasePrime: false)
        try await super.tearDown()
    }

    private func document(
        typing keys: [Key], in app: String, startsNewWord: Bool = true, completes: Bool = false, capsLock: Bool = false,
        rollsOver: Bool = false, sending: @escaping (CGEvent) -> Void = { _ in }
    ) -> TextField {
        nextPID += 1
        let field = TextField("xin ", deletesMarksWithLetter: PHTVAppDetectionService.containsUnicodeCompound(app))
        field.completes = completes
        PHTVKeyEventSenderService.testReceiver.withLockUnchecked {
            $0 = { event in
                sending(event)
                field.receive(event, event.type)
            }
        }
        if startsNewWord { PHTVEngineSessionService.requestNewSessionInternal(allowUppercasePrime: false) }
        var isOptionDown = false
        /// Lets go of the last key.
        var release: () -> Void = {}
        var lastCode: UInt16?
        for key in keys {
            PHTVAppContextService.updateFrontmostBundleCache(app)
            PHTVCacheStateService.setTestBundleId(app, forPID: nextPID)
            if key.code == 58 {
                isOptionDown.toggle()
                let event = CGEvent(keyboardEventSource: nil, virtualKey: 58, keyDown: isOptionDown)!
                event.flags = isOptionDown ? .maskAlternate : []
                _ = PHTVEventCallbackService.handle(
                    proxy: OpaquePointer(bitPattern: 1)!, type: .flagsChanged, event: event, refcon: nil)
                continue
            }
            let pid = nextPID
            func send(_ type: CGEventType) {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: key.code, keyDown: type == .keyDown)!
                event.flags = key.modifiers.union(key.isShifted ? .maskShift : []).union(capsLock ? .maskAlphaShift : [])
                    .union(key.text == nil ? [] : .madeByProgram)
                let character = key.character(capsLock: capsLock)
                var text = key.text.map { Array($0.utf16) } ?? (character == 0 ? [] : [character])
                if !text.isEmpty { event.keyboardSetUnicodeString(stringLength: text.count, unicodeString: &text) }
                event.setIntegerValueField(.eventTargetUnixProcessID, value: Int64(pid))
                // A keyboard has no process, a program that types has one.
                if key.text == nil { event.setIntegerValueField(.eventSourceUnixProcessID, value: 0) }
                let start = ProcessInfo.processInfo.systemUptime
                let answer = PHTVEventCallbackService.handle(
                    proxy: OpaquePointer(bitPattern: 1)!, type: type, event: event, refcon: nil)
                longestHold = max(longestHold, ProcessInfo.processInfo.systemUptime - start)
                if answer != nil { field.receive(event, type) }
            }
            // Fast typists press a key before they let go of the last one.
            if !rollsOver || lastCode == key.code { release(); release = {} }
            send(.keyDown)
            release()
            release = { send(.keyUp) }
            lastCode = key.code
        }
        release()
        return field
    }

    /// The text in one of the older code tables, as the font of that table
    /// expects it.
    private static func encode(_ text: String, codeTable: Int) -> [UInt16] {
        text.flatMap { character -> [UInt16] in
            for (key, codes) in vnCodeTable[0] {
                guard let index = codes.firstIndex(of: character.utf16.first!) else { continue }
                let item = PHTVTextOutputEncoder.item(
                    UInt32(vnCodeTable[codeTable][key]![index]) | EngineBitMask.charCode, codeTable: Int32(codeTable))!
                return [item.first] + (item.second.map { [$0] } ?? [])
            }
            return Array(String(character).utf16)
        }
    }

    private func check(
        _ setup: Setup, in app: String, rounds: Int, stepByStep: Bool = false, codeTable: Int = 0, rollsOver: Bool = false
    ) {
        setup.apply()
        engineInitialize()
        PHTVEngineRuntimeFacade.setSendKeyStepByStepEnabled(stepByStep)
        var generator = TypingSimulator.Generator(state: Self.number("PHTV_SEED") ?? 20_261_222)
        for _ in 0..<rounds {
            let keys = TypingSimulator.randomKeys(vni: setup.inputType == 1, count: 24, using: &generator)
            let expected = (try? TypingSimulator.type(keys, after: "xin ", capsLock: setup.capsLock)) ?? "?"
            PHTVEngineRuntimeFacade.setCurrentCodeTable(Int32(codeTable))
            let field = document(typing: keys, in: app, capsLock: setup.capsLock, rollsOver: rollsOver)
            PHTVEngineRuntimeFacade.setCurrentCodeTable(0)
            // Some apps get the letters of table 3 in one piece.
            let isRight = codeTable == 3
                ? field.text.precomposedStringWithCanonicalMapping == expected
                : field.units == Self.encode(expected, codeTable: codeTable)
            if !isRight {
                XCTFail("""
                    \(app), \(setup.name), code table \(codeTable): \(TypingSimulator.name(of: keys)) → \
                    [\(field.text)], not [\(String(decoding: Self.encode(expected, codeTable: codeTable), as: UTF16.self))] ([\(expected)])
                    """)
                return
            }
        }
    }

    func testOlderCodeTables() {
        for codeTable in 1...4 {
            for app in ["com.apple.TextEdit", "com.google.Chrome", "com.microsoft.Word", "net.whatsapp.WhatsApp", "com.vng.zalo"] {
                check(Setup(), in: app, rounds: 8, codeTable: codeTable)
                check(Setup(name: "step by step"), in: app, rounds: 4, stepByStep: true, codeTable: codeTable)
            }
        }
    }

    func testEveryAppGetsTheSameText() {
        let macros = [("btw", "by the way"), ("đc", "được"), ("tt", "thông tin")]
            .map { MacroItem(shortcut: $0, expansion: $1) }
        let setups = [
            Setup(), Setup(name: "VNI", inputType: 1), Setup(name: "macros", macros: macros),
            Setup(name: "not Vietnamese", restoreMode: .nonVietnamese, restoresWrongSpelling: 1),
            Setup(name: "quick", quickTelex: 1, quickConsonants: 1),
            Setup(name: "Caps Lock", macros: macros, capsLock: true),
        ]
        let rounds = Int(Self.number("PHTV_ROUNDS") ?? 4)
        for app in Self.apps {
            // PHTV waits between the keys it sends to a terminal.
            let isTerminal = PHTVAppDetectionService.isTerminalApp(app)
            for setup in isTerminal ? Array(setups.prefix(3)) : setups {
                check(setup, in: app, rounds: isTerminal ? 1 : rounds)
            }
            check(Setup(name: "step by step", macros: macros), in: app, rounds: isTerminal ? 1 : rounds, stepByStep: true)
            check(Setup(name: "the last key still down", macros: macros), in: app, rounds: isTerminal ? 1 : rounds, rollsOver: true)
        }
    }

    /// PHTV types text on the key "a", which may be the one still held down
    /// when the key for its tone comes: "barn" was "ản" in 3.7.26.
    func testAKeyMayStillBeDownWhenTheNextOneComes() {
        Setup().apply()
        engineInitialize()
        for app in ["com.apple.TextEdit", "com.google.Chrome", "com.vng.zalo", "com.anthropic.claudefordesktop", "com.microsoft.VSCode"] {
            for (keys, text) in [
                ("barn mowis", "bản mới"), ("chuaw", "chưa"), ("quas", "quá"), ("dduaw", "đưa"), ("vuawf phast", "vừa phát"),
                ("khawsc", "khắc"), ("tari nafo haxy", "tải nào hãy"), ("aans", "ấn"),
            ] {
                let field = document(typing: TypingSimulator.keys(keys + " "), in: app, rollsOver: true)
                XCTAssertEqual(field.text, "xin " + text + " ", app)
            }
        }
    }

    /// What the keys go to in a virtual machine may be a browser's address bar
    /// or a spreadsheet, which put a suggestion after what is typed. PHTV cannot
    /// see that from outside, and has to come out right all the same.
    func testSuggestionsInsideAVirtualMachine() {
        for (setup, keys, text) in [
            (Setup(), "chaof tieengs vieetj ", "chào tiếng việt "),
            (Setup(), "dduwowngf TRUWOWNGF", "đường TRƯỜNG"),
            (Setup(), "market soos", "market số"),
            (Setup(name: "VNI", inputType: 1), "d9u7o7ng2 ha2 no65i ", "đường hà nội "),
        ] {
            setup.apply()
            engineInitialize()
            let field = document(typing: TypingSimulator.keys(keys), in: Self.winport, completes: true)
            XCTAssertEqual(field.text, "xin " + text, setup.name)
        }
    }

    /// Winport types what PHTV sends inside the machine: a word in one piece
    /// comes there as fast as a letter, also for those who chose key by key.
    func testAWordGoesIntoAVirtualMachineAtOnce() {
        Setup().apply()
        engineInitialize()
        PHTVEngineRuntimeFacade.setSendKeyStepByStepEnabled(true)
        for codeTable in [0, 3] {
            PHTVEngineRuntimeFacade.setCurrentCodeTable(Int32(codeTable))
            var texts: [String] = []
            let field = document(typing: TypingSimulator.keys("dduwowcj"), in: Self.winport) { event in
                var length = 0
                var typed = [UniChar](repeating: 0, count: 64)
                event.keyboardGetUnicodeString(maxStringLength: 64, actualStringLength: &length, unicodeString: &typed)
                if event.type == .keyDown, event.getIntegerValueField(.keyboardEventKeycode) == Int64(KEY_A) {
                    texts.append(String(decoding: typed.prefix(length), as: UTF16.self))
                }
            }
            XCTAssertEqual(field.text, "xin được")
            // The placeholder that a suggestion gives way to, then the letters.
            XCTAssertEqual(texts.suffix(2), ["\u{202F}", "ược"], "code table \(codeTable)")
        }
    }

    // MARK: - Places

    /// What Accessibility says about the field, and how long that takes.
    private func look(at place: PHTVPlace, after delay: TimeInterval = 0) {
        PHTVFocusedPlace.testEyes.withLock {
            $0 = .init { _ in
                if delay > 0 { Thread.sleep(forTimeInterval: delay) }
                return place
            }
        }
    }

    /// The texts that PHTV typed and what came out of them.
    private func typed(_ keys: String, in app: String, completes: Bool = false) -> (text: String, events: [String]) {
        Setup().apply()
        engineInitialize()
        var events: [String] = []
        let field = document(typing: TypingSimulator.keys(keys), in: app, completes: completes) { event in
            var length = 0
            var typed = [UniChar](repeating: 0, count: 64)
            event.keyboardGetUnicodeString(maxStringLength: 64, actualStringLength: &length, unicodeString: &typed)
            if event.type == .keyDown, event.getIntegerValueField(.keyboardEventKeycode) == Int64(KEY_A) {
                events.append(String(decoding: typed.prefix(length), as: UTF16.self))
            }
        }
        return (field.text, events)
    }

    private static let placeholders: Set = ["\u{202F}", "\u{200C}"]

    /// The letters that come and go again with every accent are what "text jumps
    /// around" was about.
    func testNothingIsTypedThatDoesNotBelongInTheText() {
        let text = PHTVPlace(isPlainText: true)
        for (app, place) in [
            ("com.apple.TextEdit", text), ("com.apple.mail", text), ("ru.keepcoder.Telegram", text), ("com.apple.dt.Xcode", text),
            ("com.apple.Safari", text), ("com.google.Chrome", text), ("company.thebrowser.dia", text),
            // Nothing is known about the place, and it does not matter.
            ("com.vng.zalo", PHTVPlace()), ("com.facebook.archon.developerID", PHTVPlace()), ("com.hnc.Discord", PHTVPlace()),
            ("com.anthropic.claudefordesktop", PHTVPlace()), ("com.microsoft.VSCode", PHTVPlace()), ("com.apple.Terminal", PHTVPlace()),
        ] {
            look(at: place)
            let (text, events) = typed("tieengs vieetj raats ddepj ", in: app)
            XCTAssertEqual(text, "xin tiếng việt rất đẹp ", app)
            XCTAssertTrue(Self.placeholders.isDisjoint(with: events), "\(app): \(events)")
        }
    }

    /// The first Backspace takes the suggestion there instead of a letter.
    func testSuggestionsGiveWayWhereThereAreAny() {
        for (app, place) in [
            ("com.google.Chrome", PHTVPlace(isAddressBar: true)), ("com.apple.Safari", PHTVPlace(isAddressBar: true)),
            ("com.google.Chrome", PHTVPlace(isPlainText: true, isGoogleSheets: true)),
            ("com.microsoft.Excel", PHTVPlace(isPlainText: true)), ("com.apple.iWork.Numbers", PHTVPlace(isPlainText: true)),
            ("com.apple.iCal", PHTVPlace()), ("com.apple.finder", PHTVPlace()),
        ] {
            look(at: place)
            let (text, events) = typed("tieengs vieetj ddang", in: app, completes: true)
            XCTAssertEqual(text, "xin tiếng việt đang", app)
            XCTAssertFalse(Self.placeholders.isDisjoint(with: events), "\(app): \(events)")
        }
    }

    /// An app that is busy answers late. Its text is late then, but PHTV must
    /// not make that worse: letters that correct nothing go through at once.
    func testASlowAppHoldsNoLetterBack() {
        for app in [
            "com.apple.TextEdit", "com.google.Chrome", "com.vng.zalo", "com.microsoft.VSCode", "com.apple.dt.Xcode", "com.apple.Terminal",
        ] {
            look(at: PHTVPlace(isPlainText: true), after: 0.2)
            longestHold = 0
            let (text, _) = typed("con cho con chim con voi con", in: app)
            XCTAssertEqual(text, "xin con cho con chim con voi con", app)
            XCTAssertLessThan(longestHold, 0.05, app)
        }
    }

    /// Nothing is known yet when the first letter comes, and later letters are
    /// typed by PHTV. They stay in order.
    func testTheFirstLettersInATerminal() {
        look(at: PHTVPlace(isPlainText: false), after: 0.03)
        for app in ["com.apple.Terminal", "com.googlecode.iterm2"] {
            XCTAssertEqual(typed("ddi dduwowngf nayf", in: app).text, "xin đi đường này", app)
        }
        look(at: PHTVPlace(isTerminalPanel: true), after: 0.03)
        XCTAssertEqual(typed("ddi dduwowngf nayf", in: "com.microsoft.VSCode").text, "xin đi đường này")
    }

    /// The word typed in one app is not next to the cursor of another, however
    /// the user got there.
    func testAnotherAppStartsANewWord() {
        Setup().apply()
        engineInitialize()
        let first = document(typing: TypingSimulator.keys("toa"), in: "com.apple.TextEdit", startsNewWord: true)
        let second = document(typing: TypingSimulator.keys("s"), in: "com.google.Chrome", startsNewWord: false)
        XCTAssertEqual(first.text, "xin toa")
        XCTAssertEqual(second.text, "xin s")
    }

    /// Snippet tools, password managers and dictation write with the A key or
    /// the space bar, each event with a text of its own.
    func testTextFromAnotherProgramStaysAsItIs() {
        Setup(macros: [MacroItem(shortcut: "btw", expansion: "by the way")]).apply()
        engineInitialize()
        let text = "Haas: xin chào, baa  btw … https://a.vn/aaa?ww=ddd 20k aa"
        for app in ["com.apple.TextEdit", "com.google.Chrome", "com.apple.Terminal"] {
            for (code, length) in [(KEY_A, 1), (KEY_A, 20), (KEY_SPACE, 20)] {
                let pieces = stride(from: 0, to: text.count, by: length).map { start in
                    Key(code: code, text: String(text.dropFirst(start).prefix(length)))
                }
                let keys = TypingSimulator.keys("toa") + pieces + TypingSimulator.keys("s tieengs ")
                XCTAssertEqual(document(typing: keys, in: app).text, "xin toa" + text + "s tiếng ", "\(app), key \(code), \(length)")
            }
        }
    }

    func testCommonWordsInBothLanguages() {
        Setup().apply()
        engineInitialize()
        for text in ["cars ", "virus ", "for ", "first ", "was ", "market, ", "responsibilities "] {
            XCTAssertEqual(document(typing: TypingSimulator.keys(text), in: "com.apple.TextEdit").text, "xin " + text)
        }
        XCTAssertEqual(document(typing: TypingSimulator.keys("chaof tieengs vieetj "), in: "com.apple.TextEdit").text, "xin chào tiếng việt ")
    }

    // MARK: - Keys that end a word

    /// Shift+Return is a new line where Return alone sends the message, and an
    /// arrow with Option goes a whole word. "cars" was on screen as "cá".
    func testTheKeyThatEndsAWordKeepsItsModifiers() {
        Setup(macros: [MacroItem(shortcut: "btw", expansion: "by the way")]).apply()
        engineInitialize()
        for app in ["com.apple.TextEdit", "com.google.Chrome", "net.whatsapp.WhatsApp", "com.apple.Terminal"] {
            for (code, modifiers) in [
                (KEY_RETURN, CGEventFlags()), (KEY_RETURN, .maskShift), (KEY_RETURN, .maskCommand), (KEY_RETURN, .maskControl),
                (KEY_RETURN, .maskAlternate), (KEY_TAB, .maskShift), (KeyCode.leftArrow, .maskAlternate),
            ] {
                let key = Key(code: code, isShifted: modifiers == .maskShift, modifiers: modifiers.subtracting(.maskShift))
                for (word, text) in [("cars", "cars"), ("btw", "by the way"), ("tieengs", "tiếng")] {
                    if word == "btw", code != KEY_RETURN { continue }
                    let field = document(typing: TypingSimulator.keys(word) + [key], in: app)
                    XCTAssertEqual(field.text, "xin " + text, "\(app), \(code)")
                    XCTAssertEqual(field.keys.last?.code, code, "\(app), \(word)")
                    let held = field.keys.last?.flags.intersection([.maskShift, .maskCommand, .maskControl, .maskAlternate])
                    XCTAssertEqual(held, modifiers, "\(app), \(word), \(code)")
                }
            }
            XCTAssertEqual(document(typing: TypingSimulator.keys("cars") + [Key(code: KEY_SPACE, isShifted: true)], in: app).text, "xin cars ")
        }
    }

    /// Zooming with Command and "-" writes nothing and changes no text.
    func testCommandsLeaveTheTextAlone() {
        Setup(macros: [MacroItem(shortcut: "btw", expansion: "by the way")]).apply()
        engineInitialize()
        for app in ["com.apple.TextEdit", "com.google.Chrome", "com.apple.Terminal"] {
            for (code, modifier) in [(KEY_MINUS, CGEventFlags.maskCommand), (KEY_SLASH, .maskCommand), (KEY_COMMA, .maskCommand),
                                     (KEY_DOT, .maskControl), (KEY_S, .maskCommand), (KEY_SPACE, .maskControl)] {
                let command = Key(code: code, modifiers: modifier)
                for (word, text) in [("btw", "btw"), ("cars", "cá"), ("tieengs", "tiếng")] {
                    let field = document(typing: TypingSimulator.keys(word) + [command], in: app)
                    XCTAssertEqual(field.text, "xin " + text, "\(app), \(code)")
                    XCTAssertEqual(field.keys.last?.code, code)
                }
                // Backspace takes a letter, not the sign on the key.
                let keys = TypingSimulator.keys("tieengs") + [command] + TypingSimulator.keys("⌫s")
                XCTAssertEqual(document(typing: keys, in: app).text, "xin tiếns", "\(app), \(code)")
            }
        }
    }

    /// Signs are on other keys on other keyboards: this one has "-" where ours
    /// has "/".
    func testASignIsTheOneOnTheKey() {
        Setup().apply()
        engineInitialize()
        for app in ["com.apple.TextEdit", "com.apple.Terminal"] {
            XCTAssertEqual(document(typing: TypingSimulator.keys("cars") + [Key(code: KEY_SLASH, text: "-")], in: app).text, "xin cars-")
        }
    }

    /// The shortcut went away and nothing came in its place.
    func testTheClipboardShortcutPastes() {
        Setup(macros: [MacroItem(shortcut: "clip", expansion: "", snippetType: .clipboard)]).apply()
        engineInitialize()
        for app in ["com.apple.TextEdit", "com.google.Chrome", "com.apple.Spotlight", "com.apple.Terminal"] {
            XCTAssertEqual(document(typing: TypingSimulator.keys("a clip x"), in: app).text, "xin a ‹clipboard› x", app)
        }
    }

    func testCapsLockInOlderCodeTables() {
        for codeTable in [1, 2, 3] {
            check(Setup(name: "Caps Lock", capsLock: true), in: "com.apple.TextEdit", rounds: 6, codeTable: codeTable)
        }
    }

    // MARK: - Other keys

    /// The key that gives the typed letters back can be Option on its own.
    func testOptionGivesBackTheTypedLetters() {
        Setup().apply()
        engineInitialize()
        PHTVEngineRuntimeFacade.setCustomEscapeKey(58)
        let option = [Key(code: 58), Key(code: 58)]
        for app in ["com.apple.TextEdit", "com.google.Chrome"] {
            XCTAssertEqual(document(typing: TypingSimulator.keys("chaof") + option, in: app).text, "xin chaof", app)
            XCTAssertEqual(document(typing: TypingSimulator.keys("chaof ") + option, in: app).text, "xin chào ", app)
        }
    }

    /// Held down, the pause key writes what is on the keys. The word before it
    /// is finished then, and Vietnamese goes on after it.
    func testThePauseKey() {
        Setup().apply()
        engineInitialize()
        PHTVEngineRuntimeFacade.setPauseKeyEnabled(1)
        PHTVEngineRuntimeFacade.setPauseKey(58)
        func held(_ text: String) -> [Key] {
            [Key(code: 58)] + TypingSimulator.keys(text).map {
                var key = $0
                key.modifiers = .maskAlternate
                return key
            } + [Key(code: 58)]
        }
        for escapeKey in [Int32(KEY_ESC), 58] {
            // The same key can give the typed letters back. Vietnamese was
            // off for good after that.
            PHTVEngineRuntimeFacade.setCustomEscapeKey(escapeKey)
            for app in ["com.apple.TextEdit", "com.google.Chrome"] {
                let keys = TypingSimulator.keys("tie") + held("aas Dd") + TypingSimulator.keys("s tieengs ")
                let field = document(typing: keys, in: app)
                XCTAssertEqual(field.text, "xin tieaas Dds tiếng ", app)
                XCTAssertFalse(field.keys.contains { $0.flags.contains(.maskAlternate) }, "Option-A writes å")
                let alone = document(typing: TypingSimulator.keys("chaof") + held("") + TypingSimulator.keys(" tieengs"), in: app)
                XCTAssertEqual(alone.text, "xin \(escapeKey == 58 ? "chaof" : "chào") tiếng", app)
            }
        }
    }

    /// Neither language changes letters that were typed in the other.
    func testTheOtherLanguageStartsANewWord() {
        Setup(macros: [MacroItem(shortcut: "btw", expansion: "by the way")]).apply()
        engineInitialize()
        PHTVEngineRuntimeFacade.setUseMacroInEnglishMode(1)
        defer { PHTVEngineRuntimeFacade.setUseMacroInEnglishMode(0) }
        for (first, second, text) in [("tie", "s ", "ties "), ("chaof", "s ", "chàos "), ("bt", "w ", "btw ")] {
            for language: Int32 in [1, 0] {
                PHTVEngineRuntimeFacade.setCurrentLanguage(language)
                _ = document(typing: TypingSimulator.keys("x"), in: "com.apple.TextEdit")
                let before = document(typing: TypingSimulator.keys(first), in: "com.apple.TextEdit").text
                PHTVEngineRuntimeFacade.setCurrentLanguage(1 - language)
                nextPID -= 1
                let after = document(typing: TypingSimulator.keys(second), in: "com.apple.TextEdit", startsNewWord: false).text
                let isEnglish = language == 0
                XCTAssertEqual(before + after, "xin " + (isEnglish && first == "chaof" ? "chaof" : String(text.dropLast(2))) + "xin " + (isEnglish && second == "w " ? "ư " : second))
            }
        }
    }

    func testSentencesStartWithACapitalInBothLanguages() {
        for (language, keys, text) in [(Int32(1), "ok. xin chaof", "ok. Xin chào"), (0, "ok. hello", "ok. Hello")] {
            Setup(capitalizesSentences: 1).apply()
            engineInitialize()
            PHTVEngineRuntimeFacade.setCurrentLanguage(language)
            for app in ["com.apple.TextEdit", "com.google.Chrome"] {
                XCTAssertEqual(document(typing: TypingSimulator.keys(keys), in: app).text, "xin " + text, app)
            }
        }
    }

    /// Return is not sent on: a launcher would open what it found for "btw".
    func testAShortcutInALauncherKeepsTheKeyThatEndedIt() {
        Setup(macros: [MacroItem(shortcut: "btw", expansion: "by the way")]).apply()
        engineInitialize()
        for app in ["com.apple.Spotlight", "com.raycast.macos"] {
            XCTAssertEqual(document(typing: TypingSimulator.keys("btw x"), in: app).text, "xin by the way x", app)
            XCTAssertEqual(document(typing: TypingSimulator.keys("btw,"), in: app).text, "xin by the way,", app)
            XCTAssertEqual(document(typing: TypingSimulator.keys("btw") + [Key(code: KEY_RETURN)], in: app).text, "xin by the way", app)
        }
    }

    func testEnglishModeOnlyExpandsShortcuts() {
        Setup(macros: [MacroItem(shortcut: "btw", expansion: "by the way")]).apply()
        engineInitialize()
        PHTVEngineRuntimeFacade.setCurrentLanguage(0)
        let usesMacros = PHTVEngineRuntimeFacade.useMacroInEnglishMode()
        defer { PHTVEngineRuntimeFacade.setUseMacroInEnglishMode(usesMacros) }
        PHTVEngineRuntimeFacade.setUseMacroInEnglishMode(1)
        for app in ["com.apple.TextEdit", "com.google.Chrome", "com.apple.Terminal"] {
            for (keys, text) in [("Tooi btw, ", "Tooi by the way, "), ("btx⌫w ", "by the way "), ("abtw ", "abtw "), ("vieetj ", "vieetj ")] {
                XCTAssertEqual(document(typing: TypingSimulator.keys(keys), in: app).text, "xin " + text, app)
            }
        }
        PHTVEngineRuntimeFacade.setUseMacroInEnglishMode(0)
        XCTAssertEqual(document(typing: TypingSimulator.keys("btw "), in: "com.apple.TextEdit").text, "xin btw ")
    }

    // MARK: - Time

    /// The key waits for PHTV before it reaches the app. This is the time PHTV
    /// itself needs, without the app that answers a question.
    func testAKeyIsNotHeldBack() {
        Setup(macros: (0..<2000).map { MacroItem(shortcut: "gt\($0)", expansion: "gõ tắt \($0)") }).apply()
        engineInitialize()
        let text = "xin chaof tooi laf nguwowif vieetj nam yesterday i went to the market with my friends tieengs vieetj raats ddepj "
        let keys = TypingSimulator.keys(String(repeating: text, count: 10))
        for app in ["com.apple.TextEdit", "com.google.Chrome"] {
            _ = document(typing: keys, in: app)
            let start = ContinuousClock.now
            _ = document(typing: keys, in: app)
            let perKey = (ContinuousClock.now - start) / keys.count
            print("[time] \(app): \(perKey) a key")
            XCTAssertLessThan(perKey, .microseconds(500), app)
        }
    }
}
