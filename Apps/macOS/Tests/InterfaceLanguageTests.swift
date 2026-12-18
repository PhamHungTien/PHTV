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
    private static let sourceRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("PHTV")

    /// Every L("...") key in the app's source, unescaped like the compiler does.
    private static func sourceKeys() throws -> [String: String] {
        let literal = try NSRegularExpression(pattern: #"\bL\("((?:[^"\\\n]|\\.)*)""#)
        var keys: [String: String] = [:]
        let enumerator = FileManager.default.enumerator(at: sourceRoot, includingPropertiesForKeys: nil)
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "swift" else { continue }
            let text = try String(contentsOf: url, encoding: .utf8)
            for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
                let line = String(line)
                if line.trimmingCharacters(in: .whitespaces).hasPrefix("//") { continue }
                let range = NSRange(line.startIndex..., in: line)
                for match in literal.matches(in: line, range: range) {
                    guard let keyRange = Range(match.range(at: 1), in: line) else { continue }
                    keys[unescape(String(line[keyRange]))] = url.lastPathComponent
                }
            }
        }
        return keys
    }

    private static func unescape(_ source: String) -> String {
        var result = ""
        var iterator = source.makeIterator()
        while let character = iterator.next() {
            guard character == "\\", let next = iterator.next() else {
                result.append(character)
                continue
            }
            switch next {
            case "n": result.append("\n")
            case "t": result.append("\t")
            default: result.append(next)
            }
        }
        return result
    }

    private static func formatSpecifiers(_ text: String) -> [String] {
        let pattern = try? NSRegularExpression(pattern: #"%(%|@|\.\d+f|d|ld|lld|f)"#)
        let range = NSRange(text.startIndex..., in: text)
        return (pattern?.matches(in: text, range: range) ?? []).compactMap {
            Range($0.range, in: text).map { String(text[$0]) }
        }.sorted()
    }

    func testEnglishTableShipsWithTheApp() {
        XCTAssertGreaterThan(PHTVLocalization.englishTable.count, 500)
    }

    func testEveryInterfaceKeyHasAnEnglishTranslation() throws {
        let keys = try Self.sourceKeys()
        XCTAssertGreaterThan(keys.count, 500, "source scan found too few keys")
        let table = PHTVLocalization.englishTable
        let missing = keys.filter { table[$0.key] == nil }
        XCTAssertTrue(missing.isEmpty, "no English for: \(missing.sorted { $0.key < $1.key }.prefix(20))")
        for key in keys.keys {
            guard let english = table[key] else { continue }
            XCTAssertEqual(Self.formatSpecifiers(key), Self.formatSpecifiers(english),
                           "format values differ for \"\(key)\"")
        }
    }

    func testNamesShownFromStoredValuesAreTranslated() {
        let table = PHTVLocalization.englishTable
        let shown = SettingsTab.allCases.map(\.rawValue)
            + SettingsTabSection.allCases.map(\.rawValue)
            + ConvertInputMode.allCases.map(\.rawValue)
            + SettingsItem.allItems.map(\.title)
        for key in shown where key.unicodeScalars.contains(where: { $0.value > 0x7F }) {
            XCTAssertNotNil(table[key], "no English for \"\(key)\"")
        }
    }

    func testEnglishOnlyWhenChosen() {
        XCTAssertEqual(PHTVLocalization.translate("Đóng", to: .vietnamese), "Đóng")
        XCTAssertEqual(PHTVLocalization.translate("Đóng", to: .english), "Close")
        // Unknown text falls back to the Vietnamese it was given.
        XCTAssertEqual(PHTVLocalization.translate("Chưa có bản dịch xyz", to: .english), "Chưa có bản dịch xyz")
        XCTAssertEqual(String(format: PHTVLocalization.translate("%@ ứng dụng", to: .english), "3"), "3 apps")
    }

    func testLanguageChoiceIsSavedAndVietnameseIsTheDefault() {
        let suiteName = "PHTVInterfaceLanguageTests"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(PHTVLocalization.storedLanguage(defaults: defaults), .vietnamese)
        defaults.set("en", forKey: PHTVLocalization.defaultsKey)
        XCTAssertEqual(PHTVLocalization.storedLanguage(defaults: defaults), .english)
        defaults.set("fr", forKey: PHTVLocalization.defaultsKey)
        XCTAssertEqual(PHTVLocalization.storedLanguage(defaults: defaults), .vietnamese)
    }

    func testSettingsSearchFindsEnglishWords() {
        XCTAssertTrue(SettingsItem.search("language").contains { $0.title == "Ngôn ngữ giao diện" })
        XCTAssertTrue(SettingsItem.search("encoding").contains { $0.title == "Bảng mã" })
        XCTAssertTrue(SettingsItem.search("bảng mã").contains { $0.title == "Bảng mã" })
    }
}
