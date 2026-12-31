//
//  InterfaceLanguageTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class InterfaceLanguageTests: XCTestCase {
    // The String Catalog itself is checked against the source by
    // scripts/tools/repository_policy.swift (run by `scripts/dev.swift
    // metadata-check`): the test host may not read files in ~/Documents.

    /// English lookups compiled into the app from Localizable.xcstrings.
    private static func compiledEnglishTable() -> [String: Any] {
        let bundle = Bundle.main
        var table: [String: Any] = [:]
        for type in ["strings", "stringsdict"] {
            if let url = bundle.url(forResource: "Localizable", withExtension: type, subdirectory: nil, localization: "en"),
               let entries = NSDictionary(contentsOf: url) as? [String: Any] {
                table.merge(entries) { current, _ in current }
            }
        }
        return table
    }

    func testEnglishShipsWithTheApp() {
        XCTAssertGreaterThan(Self.compiledEnglishTable().count, 700)
    }

    /// "Cài đặt › Thông tin" in a text names a page there is, in both languages.
    func testTextsNameTheRightPage() {
        let table = Self.compiledEnglishTable()
        var found = 0
        for (text, english) in table {
            guard let place = text.range(of: "trong Cài đặt › ") else { continue }
            let page = SettingsTab.allCases.first { text[place.upperBound...].hasPrefix($0.rawValue) }
            let englishPage = page.flatMap { table[$0.rawValue] as? String }
            XCTAssertNotNil(page, text)
            XCTAssertTrue((english as? String)?.contains("Settings › \(englishPage ?? "?")") ?? false, text)
            found += 1
        }
        XCTAssertGreaterThan(found, 0)
    }

    func testNamesShownFromStoredValuesAreTranslated() {
        let shown = SettingsTab.allCases.map(\.rawValue)
            + SettingsTabSection.allCases.map(\.rawValue)
            + ConvertInputMode.allCases.map(\.rawValue)
            + SettingsItem.allItems.map(\.title)
            + ["Cài đặt PHTV", "Về PHTV"]
        for key in shown where key.unicodeScalars.contains(where: { $0.value > 0x7F }) {
            XCTAssertNotEqual(PHTVLocalization.translate(key, to: .english), key, "app bundle has no English for \"\(key)\"")
        }
    }

    func testLookupFollowsTheChosenLanguage() {
        XCTAssertEqual(PHTVLocalization.translate("Đóng", to: .vietnamese), "Đóng")
        XCTAssertEqual(PHTVLocalization.translate("Đóng", to: .english), "Close")
        // Unknown text falls back to the Vietnamese it was given.
        XCTAssertEqual(PHTVLocalization.translate("Chưa có bản dịch xyz", to: .english), "Chưa có bản dịch xyz")

        let one = 1
        let three = 3
        XCTAssertEqual(PHTVLocalization.string("\(one) ứng dụng được chọn", in: .english), "1 app selected")
        XCTAssertEqual(PHTVLocalization.string("\(three) ứng dụng được chọn", in: .english), "3 apps selected")
        XCTAssertEqual(PHTVLocalization.string("\(three) ứng dụng được chọn", in: .vietnamese), "3 ứng dụng được chọn")
        XCTAssertEqual(PHTVLocalization.string("Phiên bản \("3.7.19")", in: .english), "Version 3.7.19")
    }

    func testLanguageFollowsMacOSUnlessFixedForPHTV() {
        let suiteName = "PHTVInterfaceLanguageTests"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(PHTVLocalization.choice(defaults: defaults, domain: suiteName), .system)
        PHTVLocalization.setChoice(.fixed(.english), defaults: defaults)
        XCTAssertEqual(PHTVLocalization.choice(defaults: defaults, domain: suiteName), .fixed(.english))
        XCTAssertEqual(PHTVLocalization.resolvedLanguage(defaults: defaults, domain: suiteName), .english)
        // System Settings may write a regional identifier.
        defaults.set(["vi-VN"], forKey: PHTVLocalization.appleLanguagesKey)
        XCTAssertEqual(PHTVLocalization.fixedLanguage(defaults: defaults, domain: suiteName), .vietnamese)
        PHTVLocalization.setChoice(.system, defaults: defaults)
        XCTAssertNil(PHTVLocalization.fixedLanguage(defaults: defaults, domain: suiteName))

        XCTAssertEqual(PHTVLocalization.systemLanguage(preferredLanguages: ["vi-VN", "en-US"]), .vietnamese)
        XCTAssertEqual(PHTVLocalization.systemLanguage(preferredLanguages: ["en-GB", "vi"]), .english)
        XCTAssertEqual(PHTVLocalization.systemLanguage(preferredLanguages: ["fr-FR", "vi-VN"]), .vietnamese)
        // Neither language in the list: English.
        XCTAssertEqual(PHTVLocalization.systemLanguage(preferredLanguages: ["fr-FR"]), .english)
    }

    func testEarlierInstallsKeepTheirLanguage() {
        let suiteName = "PHTVInterfaceLanguageMigrationTests"
        let defaults = UserDefaults(suiteName: suiteName)!
        func reset() { defaults.removePersistentDomain(forName: suiteName) }
        defer { reset() }

        // 3.7.18 chose English with its own key.
        reset()
        defaults.set("en", forKey: PHTVLocalization.legacyLanguageKey)
        PHTVLocalization.migrateIfNeeded(defaults: defaults, domain: suiteName, isExistingInstall: true)
        XCTAssertEqual(PHTVLocalization.choice(defaults: defaults, domain: suiteName), .fixed(.english))
        XCTAssertNil(defaults.string(forKey: PHTVLocalization.legacyLanguageKey))

        // Used PHTV in Vietnamese before: stays Vietnamese whatever macOS uses.
        reset()
        PHTVLocalization.migrateIfNeeded(defaults: defaults, domain: suiteName, isExistingInstall: true)
        XCTAssertEqual(PHTVLocalization.choice(defaults: defaults, domain: suiteName), .fixed(.vietnamese))

        // New install: follows macOS.
        reset()
        PHTVLocalization.migrateIfNeeded(defaults: defaults, domain: suiteName, isExistingInstall: false)
        XCTAssertEqual(PHTVLocalization.choice(defaults: defaults, domain: suiteName), .system)

        // Runs once: a later choice is never overwritten.
        PHTVLocalization.setChoice(.fixed(.english), defaults: defaults)
        PHTVLocalization.migrateIfNeeded(defaults: defaults, domain: suiteName, isExistingInstall: true)
        XCTAssertEqual(PHTVLocalization.choice(defaults: defaults, domain: suiteName), .fixed(.english))
    }

    func testSettingsSearchFindsEnglishWords() {
        XCTAssertTrue(SettingsItem.search("language").contains { $0.title == "Ngôn ngữ · Language" })
        XCTAssertTrue(SettingsItem.search("encoding").contains { $0.title == "Bảng mã" })
        XCTAssertTrue(SettingsItem.search("bảng mã").contains { $0.title == "Bảng mã" })
    }

    @MainActor
    func testOnboardingSkipsStepsThatAreNotNeeded() {
        let steps = OnboardingStep.allCases
        XCTAssertEqual(steps.first, .welcome)
        XCTAssertEqual(steps.last, .done)
        XCTAssertEqual(OnboardingView.permissionStepIndex, OnboardingStep.permission.rawValue)
        let allOff = MacTextSubstitutionSettings(
            spellingCorrection: false, capitalization: false, periodSubstitution: false,
            smartQuotesAndDashes: false, inlinePrediction: false
        )
        XCTAssertFalse(allOff.hasConflicts)
        var oneOn = allOff
        oneOn.smartQuotesAndDashes = true
        XCTAssertTrue(oneOn.hasConflicts)
        XCTAssertEqual(TypingStepView.example(for: .vni).result, "Tiếng Việt")
    }
}
