//
//  VietnameseInputMethodGuardTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Carbon
import XCTest
@testable import PHTV

/// The input sources of a Mac that exists only in the tests.
@MainActor
final class FakeKeyboards {
    nonisolated static let telex = PHTVInputSourceDescriptor(
        identifier: "com.apple.inputmethod.VietnameseIM.VietnameseTelex",
        name: "Telex", primaryLanguage: "vi", isInputMethod: true)
    nonisolated static let simpleTelex = PHTVInputSourceDescriptor(
        identifier: "com.apple.inputmethod.VietnameseIM.VietnameseSimpleTelex",
        name: "Simple Telex", primaryLanguage: "vi", isInputMethod: true)
    nonisolated static let vni = PHTVInputSourceDescriptor(
        identifier: "com.apple.inputmethod.VietnameseIM.VietnameseVNI",
        name: "VNI", primaryLanguage: "vi", isInputMethod: true)
    nonisolated static let abc = PHTVInputSourceDescriptor(
        identifier: "com.apple.keylayout.ABC", name: "ABC", primaryLanguage: "en", isInputMethod: false)
    nonisolated static let french = PHTVInputSourceDescriptor(
        identifier: "com.apple.keylayout.French", name: "French", primaryLanguage: "fr", isInputMethod: false)
    nonisolated static let vietnameseLayout = PHTVInputSourceDescriptor(
        identifier: "com.apple.keylayout.Vietnamese", name: "Vietnamese", primaryLanguage: "vi", isInputMethod: false)
    nonisolated static let japanese = PHTVInputSourceDescriptor(
        identifier: "com.apple.inputmethod.Kotoeri.RomajiTyping.Japanese",
        name: "Hiragana", primaryLanguage: "ja", isInputMethod: true)
    nonisolated static let method = PHTVSystemVietnameseInputMethod.identifier

    var current: PHTVInputSourceDescriptor
    var layout: PHTVInputSourceDescriptor?
    var enabled: Set<String>
    var refusesToSelect = false
    var refusesToEnable = false
    /// Every change made through PHTV, in order.
    private(set) var changes: [String] = []

    private static let all = [telex, simpleTelex, vni, abc, french, vietnameseLayout, japanese]

    init(_ current: PHTVInputSourceDescriptor = abc, layout: PHTVInputSourceDescriptor? = abc, enabled: Set<String> = []) {
        self.current = current
        self.layout = layout
        self.enabled = enabled.union([current.identifier]).union(layout.map { [$0.identifier] } ?? [])
    }

    private func shortName(_ identifier: String) -> String {
        Self.all.first { $0.identifier == identifier }?.name ?? "VietnameseIM"
    }

    var control: PHTVInputSourceControl {
        PHTVInputSourceControl(
            current: { self.current },
            latinLayout: { self.layout },
            select: { identifier in
                self.changes.append("select \(self.shortName(identifier))")
                guard !self.refusesToSelect, self.enabled.contains(identifier),
                      let source = Self.all.first(where: { $0.identifier == identifier }) else { return false }
                self.current = source
                return true
            },
            enabledVietnameseInputMethods: {
                Self.all.filter { $0.composesVietnamese && self.enabled.contains($0.identifier) }
            },
            isEnabled: { self.enabled.contains($0) },
            setEnabled: { identifier, isEnabled in
                self.changes.append("\(isEnabled ? "on" : "off") \(self.shortName(identifier))")
                guard !self.refusesToEnable else { return false }
                if isEnabled { self.enabled.insert(identifier) } else { self.enabled.remove(identifier) }
                return true
            },
            hasUSLetters: { $0 == Self.abc.identifier })
    }
}

/// The Vietnamese input method built into macOS and PHTV must not type the same
/// keys: in Safari "báo tiền" came out as "bao tiin". But the user decides
/// which one types. Up to 3.7.23 PHTV took the keyboard back every time, even
/// while it got no keys, and nothing on the Mac could type Vietnamese then.
@MainActor
final class VietnameseInputMethodGuardTests: XCTestCase {
    private var typesVietnamese = true
    private var receivesKeys = true
    private var isStandInTyping = false

    private func makeGuard(_ keyboards: FakeKeyboards) -> PHTVVietnameseInputMethodGuard {
        PHTVVietnameseInputMethodGuard(
            control: keyboards.control,
            typesVietnamese: { self.typesVietnamese },
            receivesKeys: { self.receivesKeys },
            isStandInTyping: { self.isStandInTyping })
    }

    private var leavesKeys: Bool { PHTVVietnameseInputMethodGuard.leavesKeyToOtherInputMethod() }

    override func setUp() async throws {
        try await super.setUp()
        typesVietnamese = true
        receivesKeys = true
        isStandInTyping = false
    }

    override func tearDown() async throws {
        PHTVVietnameseInputMethodGuard.noteCurrentSource(composesVietnamese: false)
        try await super.tearDown()
    }

    func testOnlyInputMethodsThatComposeVietnameseConflict() {
        XCTAssertTrue(FakeKeyboards.simpleTelex.composesVietnamese)
        XCTAssertFalse(FakeKeyboards.abc.composesVietnamese)
        // This layout prints the letters on its keys; PHTV can work on top of it.
        XCTAssertFalse(FakeKeyboards.vietnameseLayout.composesVietnamese)
        // Other languages are handled by the switch to English.
        XCTAssertFalse(FakeKeyboards.japanese.composesVietnamese)
    }

    func testStartingPHTVPutsTheKeyboardOnThePlainLayout() {
        let keyboards = FakeKeyboards(FakeKeyboards.simpleTelex)
        let inputGuard = makeGuard(keyboards)

        inputGuard.choosePHTV(reason: "start")

        XCTAssertEqual(keyboards.changes, ["select ABC"])
        XCTAssertFalse(leavesKeys)
        XCTAssertNil(inputGuard.conflict)
        XCTAssertEqual(inputGuard.reportDescription, "Simple Telex – PHTV đang gõ, đã chuyển về bàn phím thường 1 lần")
    }

    /// The complaint of 27/12/2026: "nó block luôn input tiếng Việt của macOS".
    func testTheInputMethodChosenInMacOSIsNeverTakenAway() {
        let keyboards = FakeKeyboards()
        let inputGuard = makeGuard(keyboards)
        inputGuard.choosePHTV(reason: "start")

        for source in [FakeKeyboards.telex, FakeKeyboards.simpleTelex, FakeKeyboards.vni] {
            keyboards.current = source
            inputGuard.refresh(reason: "changed", sourceChanged: true)
            for _ in 0..<50 { inputGuard.refresh(reason: "health check") }
            XCTAssertEqual(keyboards.current, source)
            XCTAssertTrue(leavesKeys, "Two input methods would type the same keys")
            XCTAssertEqual(inputGuard.conflict?.layoutName, "ABC")
        }
        XCTAssertTrue(keyboards.changes.isEmpty)
    }

    func testPHTVTypesAgainAsSoonAsAPlainLayoutIsChosen() {
        let keyboards = FakeKeyboards(FakeKeyboards.telex)
        let inputGuard = makeGuard(keyboards)
        inputGuard.refresh(reason: "changed", sourceChanged: true)
        XCTAssertTrue(leavesKeys)

        keyboards.current = FakeKeyboards.abc
        inputGuard.refresh(reason: "changed", sourceChanged: true)

        XCTAssertFalse(leavesKeys)
        XCTAssertNil(inputGuard.conflict)
    }

    func testChoosingPHTVInItsMenuBringsItBack() {
        let keyboards = FakeKeyboards(FakeKeyboards.telex)
        let inputGuard = makeGuard(keyboards)
        inputGuard.refresh(reason: "changed", sourceChanged: true)

        inputGuard.choosePHTV(reason: "menu")

        XCTAssertEqual(keyboards.current, FakeKeyboards.abc)
        XCTAssertFalse(leavesKeys)
    }

    /// While macOS withholds the keys the other input method is the only one
    /// that works. PHTV takes over once it can type, not before.
    func testTheKeyboardStaysWhilePHTVGetsNoKeys() {
        receivesKeys = false
        let keyboards = FakeKeyboards(FakeKeyboards.telex)
        let inputGuard = makeGuard(keyboards)

        inputGuard.choosePHTV(reason: "start")
        inputGuard.refresh(reason: "health check")
        XCTAssertTrue(keyboards.changes.isEmpty)
        XCTAssertNil(inputGuard.conflict, "Changing back would leave nobody to type")

        receivesKeys = true
        inputGuard.refresh(reason: "health check")
        XCTAssertEqual(keyboards.changes, ["select ABC"])
    }

    func testALaterChoiceCancelsAnEarlierOne() {
        receivesKeys = false
        let keyboards = FakeKeyboards(FakeKeyboards.telex)
        let inputGuard = makeGuard(keyboards)
        inputGuard.choosePHTV(reason: "start")

        keyboards.current = FakeKeyboards.vni
        inputGuard.refresh(reason: "changed", sourceChanged: true)
        receivesKeys = true
        inputGuard.refresh(reason: "health check")

        XCTAssertEqual(keyboards.current, FakeKeyboards.vni)
        XCTAssertTrue(keyboards.changes.isEmpty)
    }

    func testEnglishModeLeavesTheOtherInputMethodAlone() {
        typesVietnamese = false
        let keyboards = FakeKeyboards(FakeKeyboards.simpleTelex)
        let inputGuard = makeGuard(keyboards)

        inputGuard.choosePHTV(reason: "start")
        inputGuard.refresh(reason: "health check")

        XCTAssertTrue(keyboards.changes.isEmpty)
        XCTAssertNil(inputGuard.conflict)
    }

    func testPlainLayoutsAndOtherLanguagesAreNotTouched() {
        for source in [FakeKeyboards.abc, FakeKeyboards.vietnameseLayout, FakeKeyboards.japanese] {
            let keyboards = FakeKeyboards(source)
            makeGuard(keyboards).choosePHTV(reason: "start")
            XCTAssertTrue(keyboards.changes.isEmpty, source.identifier)
            XCTAssertFalse(leavesKeys, source.identifier)
        }
    }

    func testPHTVStandsAsideWithoutAPlainLayout() {
        let keyboards = FakeKeyboards(FakeKeyboards.simpleTelex, layout: nil)
        let inputGuard = makeGuard(keyboards)

        inputGuard.choosePHTV(reason: "start")

        XCTAssertTrue(leavesKeys)
        XCTAssertNotNil(inputGuard.conflict)
        XCTAssertNil(inputGuard.conflict?.layoutName)
    }

    /// One try for one choice, or PHTV and macOS would take turns forever.
    func testPHTVStandsAsideWhenMacOSRefusesTheChange() {
        let keyboards = FakeKeyboards(FakeKeyboards.simpleTelex)
        keyboards.refusesToSelect = true
        let inputGuard = makeGuard(keyboards)

        inputGuard.choosePHTV(reason: "start")
        for _ in 0..<5 { inputGuard.refresh(reason: "health check") }

        XCTAssertEqual(keyboards.changes, ["select ABC"])
        XCTAssertTrue(leavesKeys)
        XCTAssertEqual(inputGuard.conflict?.layoutName, "ABC")
    }

    /// PHTV selected that input method itself, to type while it gets no keys.
    func testTheStandInIsNotAChoiceOfTheUser() {
        receivesKeys = false
        let keyboards = FakeKeyboards(FakeKeyboards.telex)
        let inputGuard = makeGuard(keyboards)
        inputGuard.choosePHTV(reason: "start")
        isStandInTyping = true

        inputGuard.refresh(reason: "changed", sourceChanged: true)
        XCTAssertTrue(leavesKeys, "The keys belong to the stand-in, also when PHTV sees them again")
        receivesKeys = true
        inputGuard.refresh(reason: "health check")
        XCTAssertTrue(keyboards.changes.isEmpty, "The stand-in gives the keyboard back between two words")
        XCTAssertNil(inputGuard.conflict)

        isStandInTyping = false
        inputGuard.refresh(reason: "health check")
        XCTAssertEqual(keyboards.current, FakeKeyboards.abc)
    }

    /// The rule rests on how macOS describes its own input sources. The list
    /// of installed ones is used, since the test host has no keyboard settings.
    func testMacOSDescribesItsInputSourcesAsExpected() throws {
        for mode in PHTVSystemVietnameseInputMethod.Mode.allCases {
            XCTAssertEqual(try installedSource(mode.rawValue).composesVietnamese, true, mode.rawValue)
        }
        XCTAssertNoThrow(try installedSource(PHTVSystemVietnameseInputMethod.identifier))
        for layout in [FakeKeyboards.abc, FakeKeyboards.vietnameseLayout] {
            // Names follow the system language.
            let source = try installedSource(layout.identifier)
            XCTAssertFalse(source.isInputMethod, layout.identifier)
            XCTAssertEqual(source.primaryLanguage, layout.primaryLanguage, layout.identifier)
        }
    }

    func testLayoutsWithTheLettersOfTheUSKeyboard() {
        let control = PHTVInputSourceControl.system
        for layout in ["ABC", "US", "USInternational-PC", "British"] {
            XCTAssertTrue(control.hasUSLetters("com.apple.keylayout.\(layout)"), layout)
        }
        for layout in ["French", "German", "Dvorak", "Colemak"] {
            XCTAssertFalse(control.hasUSLetters("com.apple.keylayout.\(layout)"), layout)
        }
        XCTAssertFalse(control.hasUSLetters(PHTVSystemVietnameseInputMethod.Mode.telex.rawValue))
    }

    func testEveryTypingMethodHasItsMode() {
        XCTAssertEqual(PHTVSystemVietnameseInputMethod.modes(forInputType: InputMethod.telex.toIndex()).first, .telex)
        XCTAssertEqual(PHTVSystemVietnameseInputMethod.modes(forInputType: InputMethod.vni.toIndex()), [.vni])
        XCTAssertEqual(PHTVSystemVietnameseInputMethod.modes(forInputType: InputMethod.simpleTelex1.toIndex()).first, .simpleTelex)
        XCTAssertEqual(PHTVSystemVietnameseInputMethod.modes(forInputType: InputMethod.simpleTelex2.toIndex()).first, .simpleTelex)
    }

    private func installedSource(_ identifier: String) throws -> PHTVInputSourceDescriptor {
        let filter = [kTISPropertyInputSourceID as String: identifier] as CFDictionary
        let sources = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource]
        return try XCTUnwrap(sources?.first?.phtvDescriptor, "macOS no longer ships \(identifier)")
    }
}
