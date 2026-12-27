//
//  StandInTypistTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

/// A Mac that exists only in the tests: its keyboard, the app in front and who
/// gets the keys.
@MainActor
private final class FakeMac {
    static let browser: pid_t = 40109

    let keyboards: FakeKeyboards
    var keysAreWithheld = false
    /// The app that had Secure Input turned on.
    var holder: pid_t? = FakeMac.browser
    var inputType: Int? = InputMethod.telex.toIndex()
    var place = PHTVStandInTypist.Place(pid: 700, app: .chromium)
    var windowTitle: String?
    var letsKeyboardGo = true
    /// The user presses Tab just then.
    var leavesFieldMeanwhile = false
    private(set) var timesDisturbed = 0

    private var uptime: TimeInterval = 5000
    private var typed: UInt32 = 31211
    private var clicked: UInt32 = 800
    private var lastKey: TimeInterval = 0
    private var lastSeen: UInt64 = 1

    let defaults: UserDefaults
    private(set) var typist: PHTVStandInTypist!

    init(_ keyboards: FakeKeyboards = FakeKeyboards(), defaults: UserDefaults) {
        self.keyboards = keyboards
        self.defaults = defaults
        restart()
    }

    /// PHTV ends without a word and starts again.
    func restart() {
        typist = PHTVStandInTypist(control: keyboards.control, world: PHTVStandInTypist.World(
            uptime: { self.uptime },
            keysAreWithheld: { self.keysAreWithheld },
            holderPID: { self.holder },
            inputType: { self.inputType },
            frontPID: { self.place.pid },
            windowTitle: { self.windowTitle },
            place: { self.place },
            keys: {
                PHTVStandInTypist.KeyClock(
                    typed: self.typed, clicked: self.clicked,
                    secondsSinceLast: self.uptime - self.lastKey, lastSeen: self.lastSeen)
            },
            takeKeyboard: { change, undo in
                self.timesDisturbed += 1
                guard change(), self.letsKeyboardGo else { return .refused }
                guard !self.leavesFieldMeanwhile else {
                    undo()
                    return .leftField
                }
                return .taken
            },
            defaults: defaults,
            tidiesAfter: .zero,
            checksByItself: false))
    }

    func wait(_ seconds: TimeInterval) async {
        uptime += seconds
        typist.check()
        await typist.settle()
    }

    /// Types at an ordinary speed. `reachingPHTV`: some apps still pass keys on.
    func type(_ count: Int, every seconds: TimeInterval = 0.15, reachingPHTV: Bool = false) async {
        for _ in 0..<count {
            typed += 1
            lastKey = uptime
            if !keysAreWithheld || reachingPHTV { lastSeen += 1 }
            await wait(seconds)
        }
    }

    func click(into field: PHTVStandInSituation.Field) async {
        clicked += 1
        place.field = field
        await wait(0.1)
    }

    /// PHTV hears of it when another app comes to the front.
    func goTo(_ place: PHTVStandInTypist.Place, after seconds: TimeInterval = 0.05) async {
        self.place = place
        await wait(seconds)
    }

    func withholdKeys() async {
        keysAreWithheld = true
        typist.check()
        await wait(2)
    }

    var typesVietnamese: Bool { keyboards.current.composesVietnamese }
}

@MainActor
final class StandInTypistTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "com.phamhungtien.phtv.tests.stand-in"

    override func setUp() async throws {
        try await super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
        try await super.tearDown()
    }

    private func makeMac(_ keyboards: FakeKeyboards = FakeKeyboards()) -> FakeMac {
        FakeMac(keyboards, defaults: defaults)
    }

    private var isTidy: Bool { defaults.data(forKey: PHTVStandInTypist.loanKey) == nil }

    /// "Lâu lâu nó bị lỗi không gõ được tiếng Việt": a browser kept Secure Input
    /// after a sign-in, and PHTV got no key in any app.
    func testMacOSTypesWhileABrowserInTheBackgroundKeepsTheKeys() async {
        let mac = makeMac()
        await mac.withholdKeys()
        XCTAssertTrue(mac.keyboards.changes.isEmpty, "Nobody has typed yet")

        await mac.type(2)

        XCTAssertEqual(mac.keyboards.changes, ["on VietnameseIM", "on Telex", "select Telex"])
        XCTAssertTrue(mac.typist.isTyping)
        XCTAssertFalse(isTidy)
        await mac.type(40)
        XCTAssertEqual(mac.timesDisturbed, 1)

        // The browser lets go. PHTV waits for the end of the word.
        mac.keysAreWithheld = false
        await mac.type(6)
        XCTAssertTrue(mac.typesVietnamese)
        await mac.wait(PHTVStandInPolicy.pauseBeforeEnd)

        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertEqual(Array(mac.keyboards.changes.suffix(3)), ["select ABC", "off Telex", "off VietnameseIM"])
        XCTAssertEqual(mac.keyboards.enabled, [FakeKeyboards.abc.identifier])
        XCTAssertTrue(isTidy)
        XCTAssertEqual(mac.typist.reportDescription, "đang tắt, đã dùng 1 lần")
    }

    func testItWorksEveryTimeAgain() async {
        let mac = makeMac()
        for _ in 0..<5 {
            await mac.withholdKeys()
            await mac.type(3)
            XCTAssertTrue(mac.typesVietnamese)
            mac.keysAreWithheld = false
            await mac.wait(2)
            XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        }
        XCTAssertTrue(isTidy)
    }

    /// An input method adds marks in password fields too, and the user would
    /// only see dots.
    func testNoMarksEverGetIntoAPassword() async {
        let mac = makeMac()
        for app in [PHTVStandInSituation.App.ordinary, .chromium, .rawKeys, .prompt] {
            mac.place = .init(pid: 700, app: app, field: .password)
            await mac.withholdKeys()
            await mac.type(60)
            await mac.wait(120)
            XCTAssertNil(mac.typist.offer, "Not even offered")
            mac.typist.userAskedToBegin()
            await mac.typist.settle()
            mac.keysAreWithheld = false
            await mac.wait(1)
        }
        XCTAssertTrue(mac.keyboards.changes.isEmpty)
    }

    func testAPasswordFieldGetsThePlainKeyboardAtOnce() async {
        let mac = makeMac()
        mac.place = .init(pid: 700, app: .ordinary, field: .textField)
        await mac.withholdKeys()
        await mac.type(5)
        XCTAssertTrue(mac.typesVietnamese)

        await mac.click(into: .password)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        await mac.type(12)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)

        // Back in an ordinary field, and only once the user types there.
        await mac.click(into: .textField)
        await mac.wait(3)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        await mac.type(1)
        XCTAssertTrue(mac.typesVietnamese)
        XCTAssertEqual(mac.keyboards.changes.filter { $0 == "on Telex" }.count, 1)

        // A page can also move to the password field by itself.
        mac.place.field = .password
        await mac.wait(0.5)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
    }

    /// User name, Tab, password: the keyboard changes hands in between.
    func testTabWhileTheKeyboardChangesHands() async {
        let mac = makeMac()
        mac.place = .init(pid: 700, app: .ordinary, field: .textField)
        await mac.withholdKeys()
        mac.leavesFieldMeanwhile = true
        await mac.type(2)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        mac.place.field = .password
        await mac.type(10)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertEqual(mac.timesDisturbed, 1)

        mac.leavesFieldMeanwhile = false
        mac.place.field = .textField
        await mac.type(1)
        XCTAssertTrue(mac.typesVietnamese)

        // Through a form with many short fields: one try a second at most.
        mac.leavesFieldMeanwhile = true
        await mac.click(into: .password)
        await mac.click(into: .textField)
        let before = mac.timesDisturbed
        await mac.type(20)
        XCTAssertLessThanOrEqual(mac.timesDisturbed - before, 4)
    }

    /// Without Accessibility an ordinary app does not say what its field is.
    func testAFieldThatCouldBeAPasswordNeedsAClick() async {
        let mac = makeMac()
        mac.place = .init(pid: 700, app: .ordinary, field: .unknown)
        await mac.withholdKeys()
        XCTAssertNil(mac.typist.offer, "Nothing is wrong until the user types")
        await mac.type(50)
        XCTAssertTrue(mac.keyboards.changes.isEmpty)
        XCTAssertEqual(mac.typist.offer, .begin)

        mac.typist.userAskedToBegin()
        await mac.typist.settle()

        XCTAssertTrue(mac.typesVietnamese)
        XCTAssertEqual(mac.typist.offer, .stop)
        await mac.type(20)
        // The user asked for it, so it goes on in other apps as well.
        await mac.goTo(.init(pid: 701, app: .rawKeys, field: .unknown))
        await mac.type(3)
        XCTAssertTrue(mac.typesVietnamese)
        // But never where macOS asks for a password.
        await mac.goTo(.init(pid: 88, app: .prompt, field: .unknown))
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
    }

    /// Signing in: the browser in front has Secure Input for its password
    /// field, and the keys of the password never reach PHTV either.
    func testSigningInWithTheBrowserChangesNothing() async {
        let mac = makeMac()
        mac.place = .init(pid: FakeMac.browser, app: .chromium)
        await mac.withholdKeys()
        await mac.type(14)
        await mac.wait(20)
        await mac.type(14)
        XCTAssertTrue(mac.keyboards.changes.isEmpty)
        mac.keysAreWithheld = false
        await mac.wait(1)

        // It kept Secure Input, and the user goes on writing in it.
        await mac.withholdKeys()
        await mac.wait(15)
        await mac.type(PHTVStandInPolicy.missedKeysInHolder)
        XCTAssertTrue(mac.typesVietnamese)
    }

    /// Nobody needs a minute for a password, so later two keys are enough.
    func testTheBrowserKeptTheKeysForALongTime() async {
        let mac = makeMac()
        mac.place = .init(pid: FakeMac.browser, app: .chromium)
        await mac.withholdKeys()
        await mac.type(12)
        await mac.wait(PHTVStandInPolicy.longestSignIn)
        XCTAssertEqual(mac.timesDisturbed, 0, "Nobody is typing now")
        await mac.type(1)
        XCTAssertTrue(mac.typesVietnamese)
    }

    /// Tried by hand on 27/12/2026: a whole sentence went by without marks,
    /// because the app in front was the one that had Secure Input turned on.
    /// But a password is never typed into a field of several lines.
    func testATextOfSeveralLinesInTheAppThatKeepsTheKeys() async {
        let mac = makeMac()
        mac.place = .init(pid: FakeMac.browser, app: .ordinary, field: .textArea)
        await mac.withholdKeys()
        await mac.type(2)
        XCTAssertTrue(mac.typesVietnamese)
    }

    /// The browser signed in and shows the page behind the password, but kept
    /// Secure Input. Nobody has to type thirty letters to get it going.
    func testABrowserThatMovedOnAfterTheSignIn() async {
        let mac = makeMac()
        mac.place = .init(pid: FakeMac.browser, app: .chromium)
        mac.windowTitle = "Đăng nhập Facebook"
        await mac.withholdKeys()
        await mac.type(12)
        await mac.wait(5)
        XCTAssertTrue(mac.keyboards.changes.isEmpty)

        mac.windowTitle = "(2) Facebook"
        await mac.type(2)
        XCTAssertTrue(mac.typesVietnamese)
    }

    func testAKnownTextFieldInTheAppThatKeepsTheKeys() async {
        let mac = makeMac()
        mac.place = .init(pid: FakeMac.browser, app: .ordinary, field: .textField)
        await mac.withholdKeys()
        await mac.type(4)
        XCTAssertTrue(mac.keyboards.changes.isEmpty, "It may have left the password field a moment ago")
        await mac.wait(PHTVStandInPolicy.shortestHoldInFront)
        await mac.type(1)
        XCTAssertTrue(mac.typesVietnamese)
    }

    func testAppsThatTakeTheKeysAsTheyAre() async {
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(3)
        XCTAssertTrue(mac.typesVietnamese)

        await mac.goTo(.init(pid: 702, app: .rawKeys, field: .textField))
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        await mac.type(30)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertEqual(mac.typist.offer, .begin)

        await mac.goTo(.init(pid: 700, app: .chromium))
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        await mac.type(1)
        XCTAssertTrue(mac.typesVietnamese, "The first key after coming back is enough")
    }

    /// A page can count the moments its window is not active, as online exams do.
    func testFullScreenAppsAndPanelsKeepTheKeyboard() async {
        let mac = makeMac()
        mac.place.isDelicate = true
        await mac.withholdKeys()
        await mac.type(40)
        XCTAssertEqual(mac.timesDisturbed, 0)
        XCTAssertEqual(mac.typist.offer, .begin)
    }

    func testAKeyboardTheUserChangesStaysThatWay() async {
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(3)

        mac.keyboards.current = FakeKeyboards.abc
        await mac.type(50)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertEqual(mac.timesDisturbed, 1)

        // With macOS's own shortcut the user can still go back and forth.
        mac.keyboards.current = FakeKeyboards.telex
        await mac.type(10)
        XCTAssertTrue(mac.typesVietnamese)

        mac.keysAreWithheld = false
        await mac.wait(2)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertEqual(mac.keyboards.enabled, [FakeKeyboards.abc.identifier])
        XCTAssertTrue(isTidy)
    }

    /// System Settings › Keyboard › Input Sources: "Automatically switch to a
    /// document's input source". Every app then comes back with its own.
    func testMacOSKeepsAnInputSourceForEachApp() async {
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(3)
        await mac.wait(5)

        mac.keyboards.current = FakeKeyboards.abc
        await mac.goTo(.init(pid: 705, app: .chromium))
        await mac.wait(3)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        await mac.type(1)
        XCTAssertTrue(mac.typesVietnamese, "This was not a choice of the user")
    }

    func testAnotherInputMethodChosenByTheUserIsKept() async {
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(3)
        mac.keyboards.current = FakeKeyboards.vni
        await mac.type(3)
        mac.keysAreWithheld = false
        await mac.wait(2)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.vni)
        XCTAssertTrue(mac.keyboards.enabled.contains(FakeKeyboards.method), "VNI works only while this is on")
        XCTAssertFalse(mac.keyboards.enabled.contains(FakeKeyboards.telex.identifier))
        XCTAssertTrue(isTidy)

        // Already typed by an input method: there is nothing to do.
        await mac.withholdKeys()
        await mac.type(30)
        XCTAssertEqual(mac.timesDisturbed, 1)
        XCTAssertNil(mac.typist.offer)
    }

    func testStoppingItInTheMenuLastsUntilTheKeysAreBack() async {
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(3)
        mac.typist.userAskedToStop()
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        await mac.type(60)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertEqual(mac.typist.offer, .begin)

        mac.keysAreWithheld = false
        await mac.wait(2)
        await mac.withholdKeys()
        await mac.type(3)
        XCTAssertTrue(mac.typesVietnamese)
    }

    func testSwitchingPHTVToEnglishStopsItAtOnce() async {
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(3)
        mac.inputType = nil
        await mac.wait(0.1)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        await mac.type(40)
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertNil(mac.typist.offer)
        XCTAssertTrue(isTidy)
    }

    /// The next thing typed is the password of the Mac.
    func testTheLockScreenGetsThePlainKeyboard() async {
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(3)
        mac.typist.handBackNow(reason: "screen locked")
        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertEqual(mac.keyboards.enabled, [FakeKeyboards.abc.identifier])
        XCTAssertTrue(isTidy)
    }

    func testTheNextLaunchTidiesUpAfterACrash() async {
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(3)
        XCTAssertFalse(isTidy)

        mac.restart()
        XCTAssertTrue(mac.typesVietnamese)
        mac.typist.handBackEarlierLoan()

        XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
        XCTAssertEqual(mac.keyboards.enabled, [FakeKeyboards.abc.identifier])
        XCTAssertTrue(isTidy)
        mac.typist.handBackEarlierLoan()
        XCTAssertEqual(mac.keyboards.changes.filter { $0 == "off Telex" }.count, 1)
    }

    /// Someone who types with macOS now and then has it turned on already.
    func testInputMethodsTheUserHasOnStayOn() async {
        let own: Set = [FakeKeyboards.method, FakeKeyboards.simpleTelex.identifier]
        let mac = makeMac(FakeKeyboards(enabled: own))
        await mac.withholdKeys()
        await mac.type(3)
        XCTAssertEqual(mac.keyboards.changes, ["select Simple Telex"], "Close enough to Telex, and already there")
        mac.keysAreWithheld = false
        await mac.wait(2)
        XCTAssertEqual(mac.keyboards.changes, ["select Simple Telex", "select ABC"])
        XCTAssertTrue(own.isSubset(of: mac.keyboards.enabled))
    }

    func testItTypesTheSameWayAsPHTV() async {
        for (method, expected) in [
            (InputMethod.telex, FakeKeyboards.telex), (.vni, FakeKeyboards.vni),
            (.simpleTelex1, FakeKeyboards.simpleTelex), (.simpleTelex2, FakeKeyboards.simpleTelex),
        ] {
            let mac = makeMac()
            mac.inputType = method.toIndex()
            await mac.withholdKeys()
            await mac.type(2)
            XCTAssertEqual(mac.keyboards.current, expected)
            mac.typist.handBackNow(reason: "next")
        }
    }

    func testNothingIsLeftBehindWhenMacOSRefuses() async {
        for refusal in 0..<3 {
            let mac = makeMac()
            mac.keyboards.refusesToEnable = refusal == 0
            mac.keyboards.refusesToSelect = refusal == 1
            mac.letsKeyboardGo = refusal != 2
            await mac.withholdKeys()
            await mac.type(100)
            XCTAssertLessThanOrEqual(mac.timesDisturbed, 1, "One try is enough for now")
            XCTAssertFalse(mac.typist.isTyping)
            XCTAssertTrue(isTidy)
            guard refusal == 2 else { continue }
            XCTAssertEqual(mac.keyboards.current, FakeKeyboards.abc)
            XCTAssertEqual(mac.keyboards.enabled, [FakeKeyboards.abc.identifier])
            // The next try comes a minute later.
            mac.letsKeyboardGo = true
            await mac.wait(60)
            await mac.type(1)
            XCTAssertTrue(mac.typesVietnamese)
        }
    }

    /// macOS types on the U.S. keyboard, so "a" would come out as "q".
    func testOtherKeyboardLayoutsAreLeftAlone() async {
        let mac = makeMac(FakeKeyboards(FakeKeyboards.french, layout: FakeKeyboards.french))
        await mac.withholdKeys()
        await mac.type(40)
        XCTAssertTrue(mac.keyboards.changes.isEmpty)
        XCTAssertNil(mac.typist.offer)
    }

    func testNothingHappensWhilePHTVStillGetsTheKeys() async {
        let mac = makeMac()
        await mac.type(100)
        await mac.withholdKeys()
        await mac.type(100, reachingPHTV: true)
        XCTAssertTrue(mac.keyboards.changes.isEmpty)
        XCTAssertNil(mac.typist.offer)
        XCTAssertEqual(mac.typist.reportDescription, "Chưa dùng")
    }

    /// The newest key may still be on its way to PHTV.
    func testFastTypingIsCountedKeyByKey() async {
        let mac = makeMac()
        mac.place.app = .ordinary
        mac.place.field = .unknown
        await mac.withholdKeys()
        await mac.type(1, every: 0.03)
        XCTAssertNil(mac.typist.offer)
        await mac.type(1, every: 0.03)
        XCTAssertNil(mac.typist.offer, "One is certain, the other may still arrive")
        await mac.type(1, every: 0.03)
        XCTAssertEqual(mac.typist.offer, .begin)
    }

    /// ⌘Tab: the key is a few hundredths of a second old when the next app
    /// comes to the front.
    func testTheKeyThatChangedTheAppIsNotCounted() async {
        let mac = makeMac()
        await mac.withholdKeys()
        for pid in 701...710 {
            await mac.type(1, every: 0.01)
            await mac.goTo(.init(pid: pid_t(pid), app: .chromium), after: 0.01)
            await mac.wait(0.02)
        }
        XCTAssertNil(mac.typist.offer)
        XCTAssertEqual(mac.timesDisturbed, 0)
    }

    func testAnOpenMenuIsNotDisturbed() async {
        let mac = makeMac()
        await mac.withholdKeys()
        mac.typist.isMenuOpen = true
        await mac.type(20)
        XCTAssertEqual(mac.timesDisturbed, 0)
        mac.typist.isMenuOpen = false
        await mac.type(1)
        XCTAssertTrue(mac.typesVietnamese)
    }

    func testItCanBeTurnedOff() async {
        defaults.set(false, forKey: PHTVStandInTypist.defaultsKey)
        let mac = makeMac()
        await mac.withholdKeys()
        await mac.type(40)
        XCTAssertTrue(mac.keyboards.changes.isEmpty)
        XCTAssertEqual(mac.typist.offer, .begin, "The user can still ask for it")
    }
}

@MainActor
final class KeyboardPulseTests: XCTestCase {
    /// Tried by hand on 27/12/2026: "mwfng casc" came out as "mwfcng ác". The
    /// "c" was typed between the end of the pulse and the keys passed on.
    func testThePanelGoesWhileTheFingersAreBusy() {
        func mayEnd(_ elapsed: TimeInterval, _ sinceKey: TimeInterval?) -> Bool {
            PHTVKeyboardPulse.mayEnd(after: elapsed, sinceKey: sinceKey)
        }
        XCTAssertFalse(mayEnd(0.2, nil), "The app in front would not notice")
        XCTAssertFalse(mayEnd(0.2, 0.15))
        XCTAssertTrue(mayEnd(0.35, nil), "Nobody typed")
        XCTAssertFalse(mayEnd(0.36, 0.05), "The next key may come any moment, so it is waited for")
        XCTAssertTrue(mayEnd(0.45, 0.13), "The user stopped typing")
        XCTAssertTrue(mayEnd(0.86, 0.05), "Never longer than this")
        XCTAssertGreaterThan(PHTVKeyboardPulse.duration, 0.26, "Less does not work on macOS 27.3")
    }
}

@MainActor
final class TypingPlaceInspectorTests: XCTestCase {
    func testTheLockScreenKeepsItsPassword() {
        let console = kCGSessionOnConsoleKey as String
        XCTAssertTrue(PHTVSecureInputService.isInUse(session: [console: true]))
        XCTAssertFalse(PHTVSecureInputService.isInUse(session: [console: true, "CGSSessionScreenIsLocked": true]))
        XCTAssertFalse(PHTVSecureInputService.isInUse(session: [console: false]))
    }

    func testFieldsAreToldApartByWhatAccessibilitySays() {
        typealias Field = PHTVStandInSituation.Field
        let cases: [(String?, String?, String, Field)] = [
            ("AXTextField", "AXSecureTextField", "", .password),
            ("AXTextField", nil, "Mật khẩu", .password),
            ("AXTextField", nil, "MẬT KHẨU mới".decomposedStringWithCanonicalMapping, .password),
            ("AXTextField", nil, "Confirm password", .password),
            ("AXTextField", "AXSearchField", "Tìm kiếm", .textField),
            ("AXTextArea", nil, "Nhập tin nhắn", .textArea),
            ("AXComboBox", nil, "", .textField),
            ("AXWebArea", nil, "", .unknown),
            ("AXGroup", nil, "", .unknown),
            (nil, nil, "", .unknown),
        ]
        for (role, subrole, label, expected) in cases {
            XCTAssertEqual(
                PHTVFocusedField.kind(role: role, subrole: subrole, namesPassword: { PHTVFocusedField.namesPassword(label) }),
                expected, "\(role ?? "-")/\(subrole ?? "-") \(label)")
        }
    }

    /// The Mac this was written on has a screen of 1728 × 1117 points with a
    /// camera housing of 32.
    func testFullScreen() {
        let screen = [CGSize(width: 1728, height: 1117)]
        let menuBar = PHTVScreenWindows.Window(
            pid: 1, layer: Int(CGWindowLevelForKey(.mainMenuWindow)), frame: CGRect(x: 0, y: 0, width: 1728, height: 33))
        let zoomed = PHTVScreenWindows.Window(pid: 7, layer: 0, frame: CGRect(x: 0, y: 33, width: 1728, height: 1084))
        let small = PHTVScreenWindows.Window(pid: 7, layer: 0, frame: CGRect(x: 200, y: 100, width: 900, height: 600))
        XCTAssertFalse(PHTVScreenWindows.isFullScreen(7, windows: [menuBar, zoomed], screens: screen))
        XCTAssertTrue(PHTVScreenWindows.isFullScreen(7, windows: [zoomed], screens: screen))
        XCTAssertFalse(PHTVScreenWindows.isFullScreen(8, windows: [zoomed], screens: screen))
        XCTAssertFalse(PHTVScreenWindows.isFullScreen(7, windows: [small], screens: screen), "The menu bar hides itself")
    }

    func testAppsThatMustNotLoseTheKeyboard() {
        func isSensitive(_ bundleId: String?, _ isFullScreen: Bool) -> Bool {
            PHTVTypingPlaceInspector.needsKeyboardAllTheTime(bundleId, isFullScreen: isFullScreen)
        }
        XCTAssertTrue(isSensitive("com.apple.finder", false))
        XCTAssertTrue(isSensitive("org.safeexambrowser.SafeExamBrowser", false))
        // An online exam in the browser fills the screen, a letter in Word may too.
        XCTAssertTrue(isSensitive("com.google.Chrome", true))
        XCTAssertFalse(isSensitive("com.google.Chrome", false))
        XCTAssertFalse(isSensitive("com.microsoft.Word", true))
        XCTAssertFalse(isSensitive("com.vng.zalo", true))
        XCTAssertFalse(isSensitive(nil, true))
    }

    func testChromiumIsFoundInsideAnApp() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        func app(_ name: String, _ path: String) throws -> URL {
            let bundle = folder.appendingPathComponent("\(name).app")
            try FileManager.default.createDirectory(
                at: bundle.appendingPathComponent("Contents/Frameworks/\(path)"), withIntermediateDirectories: true)
            return bundle
        }
        // As in Zalo, Dia and Google Chrome.
        XCTAssertTrue(PHTVChromiumApps.hasChromium(inside: try app("Zalo", "Electron Framework.framework")))
        XCTAssertTrue(PHTVChromiumApps.hasChromium(
            inside: try app("Dia", "ArcCore.framework/Versions/Current/Helpers/Browser Helper (Renderer).app")))
        XCTAssertTrue(PHTVChromiumApps.hasChromium(
            inside: try app("Chrome", "Google Chrome Framework.framework/Versions/Current/Helpers/Google Chrome Helper (Renderer).app")))
        XCTAssertFalse(PHTVChromiumApps.hasChromium(inside: try app("Telegram", "Sparkle.framework/Versions/Current/Updater.app")))
        XCTAssertFalse(PHTVChromiumApps.hasChromium(inside: folder.appendingPathComponent("Missing.app")))
    }

    func testAppsWhereNoInputMethodBelongs() {
        for bundleId in ["com.1password.1password", "com.agilebits.onepassword7", "com.bitwarden.desktop",
                         "org.keepassxc.keepassxc", "com.apple.Passwords", "com.apple.keychainaccess"] {
            XCTAssertTrue(PHTVAppDetectionService.isPasswordManagerApp(bundleId), bundleId)
        }
        for bundleId in ["com.apple.SecurityAgent", "com.apple.loginwindow", "com.apple.LocalAuthentication.UIAgent"] {
            XCTAssertTrue(PHTVAppDetectionService.isSystemPromptApp(bundleId), bundleId)
        }
        XCTAssertTrue(PHTVAppDetectionService.isChromiumWebApp("com.google.Chrome.app.abcdef"))
        for bundleId in ["com.google.Chrome", "com.vng.zalo", "com.apple.Safari", nil] {
            XCTAssertFalse(PHTVAppDetectionService.isPasswordManagerApp(bundleId))
            XCTAssertFalse(PHTVAppDetectionService.isSystemPromptApp(bundleId))
            XCTAssertFalse(PHTVAppDetectionService.isChromiumWebApp(bundleId))
        }
    }
}
