//
//  PHTVLocalization.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import Observation
import os

/// Language of PHTV's own windows and menus. The interface is written in
/// Vietnamese; the English text lives in Resources/Localization/English.strings,
/// keyed by the Vietnamese text. Vietnamese stays the default whatever the
/// macOS language is, so nothing changes until someone picks English.
enum PHTVInterfaceLanguage: String, CaseIterable, Identifiable, Sendable {
    case vietnamese = "vi"
    case english = "en"

    var id: String { rawValue }

    /// Each language names itself, so anyone can find their own.
    var nativeName: String {
        switch self {
        case .vietnamese: return "Tiếng Việt"
        case .english: return "English"
        }
    }
}

enum PHTVLocalization {
    static let defaultsKey = "PHTVInterfaceLanguage"
    static let tableName = "English"

    private static let state = OSAllocatedUnfairLock(initialState: storedLanguage())

    /// English text for each Vietnamese key, loaded once.
    static let englishTable: [String: String] = loadEnglishTable()

    static var language: PHTVInterfaceLanguage {
        state.withLock { $0 }
    }

    /// Changes the language for everything drawn from now on and saves it.
    /// Callers refresh open windows (see PHTVLanguageModel).
    static func setLanguage(_ language: PHTVInterfaceLanguage, defaults: UserDefaults = .standard) {
        state.withLock { $0 = language }
        defaults.set(language.rawValue, forKey: defaultsKey)
    }

    static func storedLanguage(defaults: UserDefaults = .standard) -> PHTVInterfaceLanguage {
        defaults.string(forKey: defaultsKey).flatMap(PHTVInterfaceLanguage.init(rawValue:)) ?? .vietnamese
    }

    static func translate(_ key: String) -> String {
        translate(key, to: language)
    }

    static func translate(_ key: String, to language: PHTVInterfaceLanguage) -> String {
        guard language == .english else { return key }
        return englishTable[key] ?? key
    }

    private static func loadEnglishTable() -> [String: String] {
        let bundles = [Bundle.main, Bundle(for: BundleToken.self)]
        for bundle in bundles {
            guard let url = bundle.url(forResource: tableName, withExtension: "strings"),
                  let table = NSDictionary(contentsOf: url) as? [String: String] else {
                continue
            }
            return table
        }
        return [:]
    }

    private final class BundleToken {}
}

/// Interface text in the chosen language. The argument is the Vietnamese text.
func L(_ key: String) -> String {
    PHTVLocalization.translate(key)
}

/// Interface text with values filled in. The Vietnamese format uses %@ for
/// every value (pass them as strings) and %% for a literal percent sign.
func L(_ format: String, _ arguments: CVarArg...) -> String {
    String(format: PHTVLocalization.translate(format), arguments: arguments)
}

/// Observable copy of the language so SwiftUI windows redraw when it changes.
@MainActor
@Observable
final class PHTVLanguageModel {
    static let shared = PHTVLanguageModel()

    private(set) var language: PHTVInterfaceLanguage = PHTVLocalization.language

    static let didChangeNotification = Notification.Name("PHTVInterfaceLanguageDidChange")

    func select(_ newLanguage: PHTVInterfaceLanguage) {
        guard newLanguage != language else { return }
        PHTVLocalization.setLanguage(newLanguage)
        language = newLanguage
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }
}
