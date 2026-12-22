//
//  VietnameseInputMethodGuardTests.swift
//  PHTV
//
//  The Vietnamese input method built into macOS and PHTV must not compose the
//  same keys: in Safari "báo tiền" came out as "bao tiin".
//

import Carbon
import XCTest
@testable import PHTV

@MainActor
final class VietnameseInputMethodGuardTests: XCTestCase {
    private static let simpleTelex = PHTVInputSourceDescriptor(
        identifier: "com.apple.inputmethod.VietnameseIM.VietnameseSimpleTelex",
        name: "Simple Telex", primaryLanguage: "vi", isInputMethod: true)
    private static let abc = PHTVInputSourceDescriptor(
        identifier: "com.apple.keylayout.ABC", name: "ABC", primaryLanguage: "en", isInputMethod: false)
    private static let vietnameseLayout = PHTVInputSourceDescriptor(
        identifier: "com.apple.keylayout.Vietnamese", name: "Vietnamese", primaryLanguage: "vi", isInputMethod: false)
    private static let japanese = PHTVInputSourceDescriptor(
        identifier: "com.apple.inputmethod.Kotoeri.RomajiTyping.Japanese",
        name: "Hiragana", primaryLanguage: "ja", isInputMethod: true)

    /// Stands in for the Mac's own input sources, so tests never change them.
    @MainActor
    private final class Keyboard {
        var current: PHTVInputSourceDescriptor?
        var layout: PHTVInputSourceDescriptor?
        var accepts = true
        var selected: [String] = []
        var typesVietnamese = true
        var now = Date(timeIntervalSinceReferenceDate: 0)

        init(current: PHTVInputSourceDescriptor?, layout: PHTVInputSourceDescriptor? = VietnameseInputMethodGuardTests.abc) {
            self.current = current
            self.layout = layout
        }
    }

    private func makeControl(_ keyboard: Keyboard) -> PHTVInputSourceControl {
        PHTVInputSourceControl(
            current: { keyboard.current },
            latinLayout: { keyboard.layout },
            select: { identifier in
                keyboard.selected.append(identifier)
                guard keyboard.accepts else { return false }
                keyboard.current = keyboard.layout
                return true
            },
            enabledVietnameseInputMethods: { [Self.simpleTelex] })
    }

    private func makeGuard(_ keyboard: Keyboard) -> PHTVVietnameseInputMethodGuard {
        PHTVVietnameseInputMethodGuard(
            control: makeControl(keyboard),
            isTypingVietnamese: { keyboard.typesVietnamese },
            now: { keyboard.now })
    }

    override func tearDown() async throws {
        PHTVVietnameseInputMethodGuard.noteCurrentSource(composesVietnamese: false)
        try await super.tearDown()
    }

    func testOnlyInputMethodsThatComposeVietnameseConflict() {
        XCTAssertTrue(Self.simpleTelex.composesVietnamese)
        XCTAssertFalse(Self.abc.composesVietnamese)
        // This layout prints the letters on its keys; PHTV can work on top of it.
        XCTAssertFalse(Self.vietnameseLayout.composesVietnamese)
        // Other languages are handled by the switch to English.
        XCTAssertFalse(Self.japanese.composesVietnamese)
    }

    func testKeyboardGoesBackToThePlainLayoutWhilePHTVTypesVietnamese() {
        let keyboard = Keyboard(current: Self.simpleTelex)
        let inputGuard = makeGuard(keyboard)

        inputGuard.refresh(reason: "test")

        XCTAssertEqual(keyboard.selected, [Self.abc.identifier])
        XCTAssertEqual(keyboard.current, Self.abc)
        XCTAssertFalse(PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod())
        XCTAssertEqual(inputGuard.notice?.title, L("Đã chuyển bàn phím macOS về \(Self.abc.name)"))
        XCTAssertNil(inputGuard.notice?.layoutName)
    }

    func testEnglishModeLeavesTheOtherInputMethodAlone() {
        let keyboard = Keyboard(current: Self.simpleTelex)
        keyboard.typesVietnamese = false
        let inputGuard = makeGuard(keyboard)

        inputGuard.refresh(reason: "test")

        XCTAssertTrue(keyboard.selected.isEmpty)
        XCTAssertNil(inputGuard.notice)
    }

    /// Without Accessibility access PHTV cannot type, and the input method of
    /// macOS may be all the user has.
    func testKeyboardIsLeftAloneWhilePHTVCannotType() {
        let language = PHTVManager.currentLanguage()
        PHTVManager.setCurrentLanguage(1)
        defer { PHTVManager.setCurrentLanguage(language) }
        XCTAssertFalse(PHTVManager.isEventTapEnabled(), "The test host starts no event tap")
        let keyboard = Keyboard(current: Self.simpleTelex)

        PHTVVietnameseInputMethodGuard(control: makeControl(keyboard)).refresh(reason: "test")

        XCTAssertTrue(keyboard.selected.isEmpty)
    }

    func testPlainLayoutsAndOtherLanguagesAreNotTouched() {
        for source in [Self.abc, Self.vietnameseLayout, Self.japanese] {
            let keyboard = Keyboard(current: source)
            makeGuard(keyboard).refresh(reason: "test")
            XCTAssertTrue(keyboard.selected.isEmpty, source.identifier)
            XCTAssertFalse(PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod(), source.identifier)
        }
    }

    func testPHTVStepsAsideWhenNoPlainLayoutIsAvailable() {
        let keyboard = Keyboard(current: Self.simpleTelex, layout: nil)
        let inputGuard = makeGuard(keyboard)

        inputGuard.refresh(reason: "test")

        XCTAssertTrue(PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod())
        XCTAssertNotNil(inputGuard.notice)
        XCTAssertNil(inputGuard.notice?.layoutName)
    }

    func testPHTVStepsAsideWhenMacOSRefusesTheChange() {
        let keyboard = Keyboard(current: Self.simpleTelex)
        keyboard.accepts = false
        let inputGuard = makeGuard(keyboard)

        inputGuard.refresh(reason: "test")

        XCTAssertTrue(PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod())
        XCTAssertEqual(inputGuard.notice?.layoutName, Self.abc.name)
    }

    func testChoosingTheOtherInputMethodAgainAndAgainIsRespected() {
        let keyboard = Keyboard(current: Self.simpleTelex)
        let inputGuard = makeGuard(keyboard)
        for _ in 0..<PHTVVietnameseInputMethodPolicy.maxSwitches {
            keyboard.current = Self.simpleTelex
            inputGuard.refresh(reason: "test")
            keyboard.now += 1
        }
        XCTAssertEqual(keyboard.selected.count, PHTVVietnameseInputMethodPolicy.maxSwitches)

        keyboard.current = Self.simpleTelex
        inputGuard.refresh(reason: "test")
        XCTAssertEqual(keyboard.current, Self.simpleTelex)
        XCTAssertTrue(PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod())

        // Also later, and after a stop at a plain layout.
        keyboard.now += 3600
        keyboard.current = Self.abc
        inputGuard.refresh(reason: "test")
        XCTAssertFalse(PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod())
        keyboard.current = Self.simpleTelex
        inputGuard.refresh(reason: "test")
        XCTAssertEqual(keyboard.current, Self.simpleTelex)
        XCTAssertTrue(PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod())

        // The menu item gives the keyboard back to PHTV.
        XCTAssertEqual(inputGuard.notice?.layoutName, Self.abc.name)
        inputGuard.useLatinLayout()
        XCTAssertEqual(keyboard.current, Self.abc)
        XCTAssertFalse(PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod())
    }

    func testChangesSpreadOverTheDayNeverStopTheGuard() {
        let keyboard = Keyboard(current: Self.simpleTelex)
        let inputGuard = makeGuard(keyboard)
        for _ in 0..<20 {
            keyboard.current = Self.simpleTelex
            inputGuard.refresh(reason: "test")
            XCTAssertEqual(keyboard.current, Self.abc)
            keyboard.now += PHTVVietnameseInputMethodPolicy.switchWindow + 1
        }
        XCTAssertEqual(inputGuard.switchCount, 20)
    }

    func testMenuNoticeGoesAwayAfterAWhile() {
        let keyboard = Keyboard(current: Self.simpleTelex)
        let inputGuard = makeGuard(keyboard)
        inputGuard.refresh(reason: "test")
        XCTAssertNotNil(inputGuard.notice)

        keyboard.now += PHTVVietnameseInputMethodGuard.noticeDuration + 1
        XCTAssertNil(inputGuard.notice)
    }

    func testBugReportNamesTheOtherInputMethod() {
        let keyboard = Keyboard(current: Self.simpleTelex)
        let inputGuard = makeGuard(keyboard)
        inputGuard.refresh(reason: "test")
        XCTAssertEqual(inputGuard.reportDescription, "Simple Telex – PHTV đã chuyển về bàn phím thường 1 lần")
    }

    /// The rule rests on how macOS describes its own input sources. The list
    /// of installed ones is used, since the test host has no keyboard settings.
    func testMacOSDescribesItsInputSourcesAsExpected() throws {
        for mode in ["VietnameseTelex", "VietnameseSimpleTelex", "VietnameseVNI", "VietnameseVIQR"] {
            let identifier = "com.apple.inputmethod.VietnameseIM.\(mode)"
            XCTAssertEqual(try installedSource(identifier).composesVietnamese, true, identifier)
        }
        for layout in [Self.abc, Self.vietnameseLayout] {
            // Names follow the system language.
            let source = try installedSource(layout.identifier)
            XCTAssertFalse(source.isInputMethod, layout.identifier)
            XCTAssertEqual(source.primaryLanguage, layout.primaryLanguage, layout.identifier)
        }
    }

    private func installedSource(_ identifier: String) throws -> PHTVInputSourceDescriptor {
        let filter = [kTISPropertyInputSourceID as String: identifier] as CFDictionary
        let sources = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]
        return try XCTUnwrap(sources?.first?.phtvDescriptor, "macOS no longer ships \(identifier)")
    }
}
