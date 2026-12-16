//
//  TypingContextDiagnosticsTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class TypingContextDiagnosticsTests: XCTestCase {
    private func sample(_ effective: String?, event: String?, focused: String?, front: String?,
                        browser: Bool = true, fix: String = "Backspace") -> PHTVTypingContextSample {
        PHTVTypingContextSample(effectiveBundleId: effective, eventTargetBundleId: event,
                                focusedBundleId: focused, frontmostBundleId: front,
                                isBrowser: browser, spotlightActive: false, addressBar: false, fix: fix)
    }

    func testSummaryNamesOnlyTheSignalsThatDisagree() {
        XCTAssertEqual(
            sample("com.slidepad.slidepad", event: "com.slidepad.slidepad", focused: "com.slidepad.slidepad",
                   front: "com.slidepad.slidepad").summary,
            "typing in com.slidepad.slidepad, browser, fix: Backspace")
        XCTAssertEqual(
            sample("com.slidepad.slidepad", event: "com.apple.finder", focused: "com.slidepad.slidepad",
                   front: nil, fix: "placeholder (app)").summary,
            "typing in com.slidepad.slidepad, event app com.apple.finder, front unknown, browser, fix: placeholder (app)")
    }

    func testOnlyChangesAreRecordedAndHistoryIsCapped() {
        let diagnostics = PHTVTypingContextDiagnostics()
        let slidepad = sample("com.slidepad.slidepad", event: "com.slidepad.slidepad",
                              focused: "com.slidepad.slidepad", front: "com.slidepad.slidepad")
        XCTAssertNotNil(diagnostics.note(slidepad))
        XCTAssertNil(diagnostics.note(slidepad))
        for index in 0..<20 {
            diagnostics.note(sample("app.\(index)", event: "app.\(index)", focused: nil, front: nil, browser: false))
        }
        XCTAssertEqual(diagnostics.historyLines().count, PHTVTypingContextDiagnostics.historyLimit)
        XCTAssertTrue(diagnostics.lastSummary?.hasPrefix("typing in app.19") == true)
    }

    func testFixNames() {
        let placeholder = PHTVBackspaceAdjustmentAction.sendEmptyCharacter.rawValue
        XCTAssertEqual(PHTVTypingContextDiagnostics.fixDescription(
            spotlightTarget: false, adjustmentAction: placeholder, addressBar: true, googleSheets: false),
            "placeholder (address bar)")
        XCTAssertEqual(PHTVTypingContextDiagnostics.fixDescription(
            spotlightTarget: false, adjustmentAction: placeholder, addressBar: false, googleSheets: false),
            "placeholder (app)")
        XCTAssertEqual(PHTVTypingContextDiagnostics.fixDescription(
            spotlightTarget: false, adjustmentAction: PHTVBackspaceAdjustmentAction.none.rawValue,
            addressBar: false, googleSheets: false), "Backspace")
        XCTAssertEqual(PHTVTypingContextDiagnostics.fixDescription(
            spotlightTarget: true, adjustmentAction: placeholder, addressBar: false, googleSheets: false),
            "Accessibility")
        XCTAssertEqual(PHTVTypingContextDiagnostics.fixDescription(
            spotlightTarget: false, adjustmentAction: PHTVBackspaceAdjustmentAction.none.rawValue,
            addressBar: false, googleSheets: false, pacedDelayMs: 40), "Backspace, 40 ms apart")
        XCTAssertEqual(PHTVTypingContextDiagnostics.fixDescription(
            spotlightTarget: true, adjustmentAction: placeholder, addressBar: false, googleSheets: false,
            pacedDelayMs: 40), "Accessibility")
    }
}
