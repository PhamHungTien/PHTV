//
//  SettingsPagesTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI
import XCTest
@testable import PHTV

/// What the pages of Settings show, read from the pages themselves.
@MainActor
final class SettingsPagesTests: XCTestCase {
    private var restore: (() -> Void)?

    override func tearDown() async throws {
        restore?()
        restore = nil
        PHTVLocalization.setChoice(.fixed(.vietnamese))
        PHTVLocalization.refresh()
        try await super.tearDown()
    }

    /// Turns every setting on or off that shows or hides others.
    private func setAll(_ isOn: Bool) {
        let state = AppState.shared
        let switches: [ReferenceWritableKeyPath<AppState, Bool>] = [
            \.upperCaseFirstChar, \.autoRestoreEnglishWord, \.beepOnModeSwitch, \.restoreOnEscape,
            \.pauseKeyEnabled, \.enableEmojiHotkey, \.enableClipboardHistory, \.useMacro,
        ]
        if restore == nil {
            let old = switches.map { ($0, state[keyPath: $0]) }
            restore = { old.forEach { state[keyPath: $0.0] = $0.1 } }
        }
        switches.forEach { state[keyPath: $0] = isOn }
    }

    private func names(on tab: SettingsTab) -> [String] {
        var names: [String] = []
        let page = SettingsTabPage(tab: tab)
            .environment(AppState.shared)
            .onPreferenceChange(SettingsNamesKey.self) { value in
                MainActor.assumeIsolated { names = value }
            }
        let hosting = NSHostingView(rootView: page)
        hosting.frame = NSRect(x: 0, y: 0, width: 560, height: 700)
        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        return names
    }

    func testEveryPageIsInOneGroup() {
        XCTAssertEqual(SettingsTabSection.allCases.flatMap(\.tabs), SettingsTab.allCases)
    }

    func testTheSearchLeadsToSettingsThatAreOnTheirPage() {
        for language in PHTVInterfaceLanguage.allCases {
            PHTVLocalization.setChoice(.fixed(language))
            PHTVLocalization.refresh()
            for isOn in [true, false] {
                setAll(isOn)
                for tab in SettingsTab.allCases {
                    let page = names(on: tab)
                    for item in SettingsItem.allItems where item.tab == tab {
                        // The name of a page stands for all of it.
                        guard item.title != tab.rawValue else { continue }
                        let marked = SettingsSearchTarget(item).name(on: page)
                        XCTAssertNotNil(marked, "\(language) \(tab): \(item.title) is not among \(page)")
                        if isOn { XCTAssertEqual(marked, L(key: item.title), "\(language) \(tab)") }
                    }
                }
            }
        }
    }

    func testNoSettingIsInTwoPlaces() {
        setAll(true)
        let all = SettingsTab.allCases.flatMap { names(on: $0) }
        // Two panels have a shortcut each.
        let repeated = Dictionary(grouping: all, by: \.self).filter { $1.count > 1 }.keys
        XCTAssertEqual(Set(repeated), [L("Tổ hợp phím")])
    }

    func testARowKeepsItsControlBesideTheName() {
        let long = "Một cái tên dài hơn hẳn bề ngang còn lại của hàng, nên phải xuống dòng"
        let row = SettingsToggleRow(title: long, caption: long, isOn: .constant(true)).frame(width: 300)
        let wrapped = NSHostingView(rootView: row).fittingSize.height
        let single = NSHostingView(rootView: SettingsToggleRow(title: "Tên", isOn: .constant(true)).frame(width: 300))
            .fittingSize.height
        XCTAssertGreaterThan(wrapped, single * 2)
        // Too narrow for both: the control goes below.
        let menu = SettingsPickerRow(title: long, selectedTitle: "Telex", selection: .constant(0)) { Text("Telex").tag(0) }
        XCTAssertGreaterThan(
            NSHostingView(rootView: menu.frame(width: 260)).fittingSize.height,
            NSHostingView(rootView: menu.frame(width: 700)).fittingSize.height + 20)
    }
}
