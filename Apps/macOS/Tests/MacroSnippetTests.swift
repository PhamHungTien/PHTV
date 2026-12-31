//
//  MacroSnippetTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class MacroSnippetTests: XCTestCase {
    func testDatesLeaveTheWordsAroundThemAlone() throws {
        let date = try XCTUnwrap(DateComponents(
            calendar: .current, year: 2026, month: 3, day: 5, hour: 9, minute: 7, second: 4).date)
        let formats = [
            "dd/MM/yyyy": "05/03/2026",
            "d/M/yy": "5/3/26",
            "HH:mm:ss": "09:07:04",
            "HHhmm": "09h07",
            "Hhmm": "9h07",
            "yyyyMMdd_HHmmss": "20260305_090704",
            "SPddMMyyyy": "SP05032026",
            "Hà Nội, ngày dd tháng MM năm yyyy": "Hà Nội, ngày 05 tháng 03 năm 2026",
            "Ngày d tháng M năm yyyy": "Ngày 5 tháng 3 năm 2026",
            "sáng mùng d": "sáng mùng 5",
            "H giờ m phút": "9 giờ 7 phút",
            "yyyy年M月d日 H時m分": "2026年3月5日 9時7分",
            "yyyy년 M월 d일": "2026년 3월 5일",
            "": "",
        ]
        for (format, expected) in formats {
            XCTAssertEqual(EngineMacroSnippetRuntime.formatted(format, date: date), expected)
        }
    }

    func testAShortcutThatIsTooLongDoesNotSpoilTheOthers() {
        let short = MacroItem(shortcut: "btw", expansion: "by the way")
        let tooLong = [
            MacroItem(shortcut: String(repeating: "a", count: 300), expansion: "a"),
            MacroItem(shortcut: "long", expansion: String(repeating: "a", count: 70_000)),
        ]
        XCTAssertEqual(MacroStorage.engineBinaryData(from: tooLong + [short]), MacroStorage.engineBinaryData(from: [short]))
    }
}
