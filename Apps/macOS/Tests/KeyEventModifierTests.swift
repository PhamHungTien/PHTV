//
//  KeyEventModifierTests.swift
//  PHTV
//
//  The keys PHTV types have the modifiers they are given and no others.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import CoreGraphics
import XCTest
@testable import PHTV

final class KeyEventModifierTests: XCTestCase {
    /// macOS gives a new event the modifiers of the last key its source posted.
    /// After Option and an arrow, Backspace went on with Option and deleted the
    /// whole word before the letter that was to change.
    func testAKeyDoesNotKeepTheModifiersOfTheOneBeforeIt() throws {
        let key = try XCTUnwrap(CGEvent(
            keyboardEventSource: CGEventSource(stateID: .privateState), virtualKey: KeyCode.delete, keyDown: true))
        for left in [CGEventFlags.maskAlternate, .maskShift, .maskCommand, .maskControl, .maskAlphaShift, .maskSecondaryFn] {
            key.flags = left
            XCTAssertEqual(PHTVKeyEventSenderService.modifiers(of: key, adding: []), .maskNonCoalesced)
            XCTAssertEqual(PHTVKeyEventSenderService.modifiers(of: key, adding: .maskShift), [.maskShift, .maskNonCoalesced])
        }
    }

    func testAnArrowStaysAnArrow() throws {
        let arrow = try XCTUnwrap(CGEvent(
            keyboardEventSource: CGEventSource(stateID: .privateState), virtualKey: KeyCode.leftArrow, keyDown: true))
        arrow.flags = [.maskNumericPad, .maskSecondaryFn]
        XCTAssertEqual(
            PHTVKeyEventSenderService.modifiers(of: arrow, adding: .maskAlternate),
            [.maskNumericPad, .maskAlternate, .maskNonCoalesced])
    }
}
