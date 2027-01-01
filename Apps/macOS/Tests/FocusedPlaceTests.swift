import CoreGraphics
import XCTest
import os
@testable import PHTV

/// PHTV asks an app where the user types. However long the app takes to answer,
/// the keys may not wait for it.
@MainActor
final class FocusedPlaceTests: XCTestCase {
    /// An app that answers when it has time.
    private final class App: Sendable {
        struct State {
            var place: PHTVPlace? = PHTVPlace(bundleId: "com.example.app")
            var delay: TimeInterval = 0
            var questions = 0
        }
        let state = OSAllocatedUnfairLock(initialState: State())

        var questions: Int { state.withLock { $0.questions } }

        func answers(_ place: PHTVPlace?, after delay: TimeInterval = 0) {
            state.withLock {
                $0.place = place
                $0.delay = delay
            }
        }
    }

    private let app = App()
    private let editor = "com.example.app"

    override func setUp() async throws {
        try await super.setUp()
        let state = app.state
        PHTVFocusedPlace.testEyes.withLock {
            $0 = .init { _ in
                let delay = state.withLock { state in
                    state.questions += 1
                    return state.delay
                }
                if delay > 0 { Thread.sleep(forTimeInterval: delay) }
                return state.withLock { $0.place }
            }
        }
        PHTVFocusedPlace.forget()
    }

    override func tearDown() async throws {
        PHTVFocusedPlace.testEyes.withLock { $0 = nil }
        PHTVFocusedPlace.forget()
        try await super.tearDown()
    }

    /// In seconds.
    private func time(_ work: () -> Void) -> TimeInterval {
        let start = ProcessInfo.processInfo.systemUptime
        work()
        return ProcessInfo.processInfo.systemUptime - start
    }

    // MARK: - Nobody waits

    func testAPlainKeyNeverWaits() {
        app.answers(PHTVPlace(bundleId: editor), after: 0.3)
        XCTAssertLessThan(time { PHTVFocusedPlace.prepare(in: editor) }, 0.1)
        XCTAssertLessThan(time { for _ in 0..<50 { PHTVFocusedPlace.prepare(in: editor) } }, 0.1)
        // The one question that is under way is enough.
        Thread.sleep(forTimeInterval: 0.02)
        XCTAssertEqual(app.questions, 1)
    }

    func testACorrectionFindsTheAnswerThatThePlainKeyAskedFor() {
        app.answers(PHTVPlace(bundleId: editor, isPlainText: true), after: 0.05)
        PHTVFocusedPlace.prepare(in: editor)
        Thread.sleep(forTimeInterval: 0.15)
        var place = PHTVPlace()
        XCTAssertLessThan(time { place = PHTVFocusedPlace.current(in: editor) }, 0.03)
        XCTAssertTrue(place.isPlainText)
        XCTAssertEqual(app.questions, 1)
    }

    /// The app is busy with what was typed before. Its last answer still holds.
    func testTypingGoesOnWhileTheAppIsBusy() {
        XCTAssertEqual(PHTVFocusedPlace.current(in: editor).bundleId, editor)
        app.answers(PHTVPlace(bundleId: editor), after: 0.5)
        Thread.sleep(forTimeInterval: 0.2)
        let longest = (0..<20).map { _ in
            time {
                PHTVFocusedPlace.prepare(in: editor)
                XCTAssertEqual(PHTVFocusedPlace.current(in: editor).bundleId, editor)
            }
        }.max()!
        XCTAssertLessThan(longest, 0.05)
    }

    func testAnAppThatDoesNotAnswerHoldsAKeyForAMoment() {
        app.answers(PHTVPlace(bundleId: editor, isPlainText: true), after: 1)
        var place = PHTVPlace()
        let held = time { place = PHTVFocusedPlace.current(in: editor) }
        XCTAssertFalse(place.isPlainText, "nothing is known yet")
        XCTAssertLessThan(held, 0.3)
    }

    func testAnAppWithoutAccessibilityIsNotAskedWithEveryKey() {
        app.answers(nil)
        for _ in 0..<20 {
            PHTVFocusedPlace.prepare(in: editor)
            XCTAssertFalse(PHTVFocusedPlace.current(in: editor).isSearchField)
        }
        XCTAssertLessThanOrEqual(app.questions, 2)
    }

    // MARK: - What moves the focus

    private func press(_ code: CGKeyCode, _ flags: CGEventFlags = []) {
        PHTVFocusedPlace.keyPassed(code, flags: flags)
    }

    func testLettersLeaveTheFocusWhereItIs() {
        _ = PHTVFocusedPlace.current(in: editor)
        app.answers(PHTVPlace(bundleId: editor, isPlainText: true))
        let keys: [(CGKeyCode, CGEventFlags)] = [
            (KEY_A, []), (KEY_A, .maskShift), (KEY_SPACE, []), (KEY_DELETE, []), (KEY_DOT, []),
            // Tones in VNI can come from the keypad.
            (KEY_1, .maskNumericPad),
        ]
        for (code, flags) in keys { press(code, flags) }
        XCTAssertFalse(PHTVFocusedPlace.current(in: editor).isPlainText, "still the answer from before")
        XCTAssertEqual(app.questions, 1)
    }

    func testShortcutsTabReturnAndArrowsAskAgain() {
        let keys: [(CGKeyCode, CGEventFlags)] = [
            (KEY_L, .maskCommand), (KEY_SPACE, .maskCommand), (KEY_SPACE, .maskAlternate), (KEY_TAB, []), (KEY_RETURN, []),
            (KEY_ENTER, []), (KEY_ESC, []), (KeyCode.leftArrow, []), (KeyCode.rightArrow, .maskAlternate),
        ]
        for (code, flags) in keys {
            app.answers(PHTVPlace(bundleId: editor))
            PHTVFocusedPlace.forget()
            XCTAssertFalse(PHTVFocusedPlace.current(in: editor).isPlainText)
            app.answers(PHTVPlace(bundleId: editor, isPlainText: true))
            press(code, flags)
            XCTAssertTrue(PHTVFocusedPlace.current(in: editor).isPlainText, "\(code)")
        }
    }

    /// Raycast and Alfred can open with Option alone, and the screen that
    /// Command opens has the focus before the next letter.
    func testModifiersOfShortcutsAskAgainAndShiftDoesNot() {
        PHTVFocusedPlace.modifiersChanged([])
        PHTVFocusedPlace.forget()
        _ = PHTVFocusedPlace.current(in: editor)
        app.answers(PHTVPlace(bundleId: editor, isPlainText: true))
        PHTVFocusedPlace.modifiersChanged(.maskShift)
        PHTVFocusedPlace.modifiersChanged([])
        XCTAssertFalse(PHTVFocusedPlace.current(in: editor).isPlainText)
        PHTVFocusedPlace.modifiersChanged(.maskAlternate)
        XCTAssertTrue(PHTVFocusedPlace.current(in: editor).isPlainText)
        PHTVFocusedPlace.modifiersChanged([])
    }

    /// The answer was about a place the user has left meanwhile.
    func testAnAnswerFromBeforeTheMoveIsDropped() {
        app.answers(PHTVPlace(bundleId: editor, isNotionCodeBlock: true), after: 0.1)
        PHTVFocusedPlace.prepare(in: editor)
        Thread.sleep(forTimeInterval: 0.02)
        PHTVFocusedPlace.forget()
        app.answers(PHTVPlace(bundleId: "com.microsoft.Outlook"))
        Thread.sleep(forTimeInterval: 0.2)
        XCTAssertFalse(PHTVFocusedPlace.current(in: "com.microsoft.Outlook").isNotionCodeBlock)
    }

    /// The editor of a code block gets a treatment that spoils any other text.
    func testNothingIsLeftOfTheLastPlace() {
        app.answers(PHTVPlace(bundleId: "notion.id", isNotion: true, isNotionCodeBlock: true))
        XCTAssertTrue(PHTVFocusedPlace.current(in: "notion.id").isNotionCodeBlock)
        PHTVFocusedPlace.forget()
        app.answers(nil)
        XCTAssertFalse(PHTVFocusedPlace.current(in: "com.microsoft.Outlook").isNotionCodeBlock)
    }

    func testTheAnswerHoldsWhileTheAppIsSilentForAWhile() {
        app.answers(PHTVPlace(bundleId: "notion.id", isNotion: true, isNotionCodeBlock: true))
        _ = PHTVFocusedPlace.current(in: "notion.id")
        app.answers(nil)
        Thread.sleep(forTimeInterval: 0.2)
        PHTVFocusedPlace.prepare(in: "notion.id")
        Thread.sleep(forTimeInterval: 0.1)
        XCTAssertTrue(PHTVFocusedPlace.current(in: "notion.id").isNotionCodeBlock, "no change of treatment inside a word")
    }

    // MARK: - Answers that could do harm

    /// Spotlight closed without a key or a click: the next word goes to the app
    /// below it, by other means.
    func testASearchFieldIsCheckedAgainBeforeItsTextIsChanged() {
        app.answers(PHTVPlace(bundleId: "com.apple.Spotlight", isSearchField: true))
        XCTAssertTrue(PHTVFocusedPlace.current(in: editor).isSearchField)
        app.answers(PHTVPlace(bundleId: editor))
        Thread.sleep(forTimeInterval: 0.2)
        XCTAssertFalse(PHTVFocusedPlace.current(in: editor).isSearchField)
    }

    /// Right after Command-L a browser can still name the page.
    func testABrowserIsAskedAgainRightAfterAChange() {
        let chrome = "com.google.Chrome"
        app.answers(PHTVPlace(bundleId: chrome))
        XCTAssertFalse(PHTVFocusedPlace.current(in: chrome).isAddressBar)
        app.answers(PHTVPlace(bundleId: chrome, isAddressBar: true))
        XCTAssertTrue(PHTVFocusedPlace.current(in: chrome).isAddressBar)
        let questions = app.questions
        XCTAssertTrue(PHTVFocusedPlace.current(in: chrome).isAddressBar)
        XCTAssertEqual(app.questions, questions, "found")
    }

    /// The keys already go to another app, and the element is still the one
    /// that had the focus before.
    func testAnElementOfAnotherAppIsNotTrustedAtOnce() {
        app.answers(PHTVPlace(bundleId: "notion.id", isNotion: true, isNotionCodeBlock: true))
        _ = PHTVFocusedPlace.current(in: "com.microsoft.Outlook")
        app.answers(PHTVPlace(bundleId: "com.microsoft.Outlook", isPlainText: true))
        XCTAssertFalse(PHTVFocusedPlace.isKnown(in: "com.microsoft.Outlook"))
        let place = PHTVFocusedPlace.current(in: "com.microsoft.Outlook")
        XCTAssertFalse(place.isNotionCodeBlock)
        XCTAssertTrue(place.isPlainText)
        XCTAssertTrue(PHTVFocusedPlace.isKnown(in: "com.microsoft.Outlook"))
    }

    func testAPageIsNotAskedForEver() {
        let chrome = "com.google.Chrome"
        app.answers(PHTVPlace(bundleId: chrome))
        for _ in 0..<10 { _ = PHTVFocusedPlace.current(in: chrome) }
        XCTAssertLessThanOrEqual(app.questions, 3)
    }

    // MARK: - Names

    func testFieldsForSearching() {
        for label in ["Search", "Tìm kiếm trên máy Mac", "Filter", "Lọc thư"] { XCTAssertTrue(PHTVFocusedPlace.namesSearch(label), label) }
        for label in ["Tin nhắn", "Nội dung", "", nil] { XCTAssertFalse(PHTVFocusedPlace.namesSearch(label), label ?? "nil") }
    }
}
