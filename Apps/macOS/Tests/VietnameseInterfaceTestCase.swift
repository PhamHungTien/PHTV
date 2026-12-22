//
//  VietnameseInterfaceTestCase.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

/// For tests that compare interface text with its Vietnamese source. PHTV
/// follows the Mac's language, and the machines that run CI use English.
class VietnameseInterfaceTestCase: XCTestCase {
    private var previousChoice = PHTVInterfaceLanguageChoice.system

    override func setUp() {
        super.setUp()
        previousChoice = PHTVLocalization.choice()
        PHTVLocalization.setChoice(.fixed(.vietnamese))
        PHTVLocalization.refresh()
    }

    override func tearDown() {
        PHTVLocalization.setChoice(previousChoice)
        PHTVLocalization.refresh()
        super.tearDown()
    }
}
