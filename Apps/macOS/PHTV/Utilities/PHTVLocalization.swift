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

/// Languages PHTV's own windows and menus ship in. Vietnamese is the source
/// language of Resources/Localization/Localizable.xcstrings and English is a
/// translation in the same String Catalog, so Xcode lists every new string
/// that still needs English.
enum PHTVInterfaceLanguage: String, CaseIterable, Identifiable, Sendable {
    case vietnamese = "vi"
    case english = "en"

    var id: String { rawValue }

    var locale: Locale { Locale(identifier: rawValue) }

    /// Each language names itself, so anyone can find their own.
    var nativeName: String {
        switch self {
        case .vietnamese: return "Tiếng Việt"
        case .english: return "English"
        }
    }

    /// Matches identifiers such as "vi", "vi-VN" or "en-GB".
    init?(identifier: String) {
        guard let code = Locale.Language(identifier: identifier).languageCode?.identifier,
              let language = Self(rawValue: code) else {
            return nil
        }
        self = language
    }
}

/// What the interface language follows.
enum PHTVInterfaceLanguageChoice: Hashable, Identifiable, Sendable {
    /// The language macOS picks for PHTV from the person's preferred languages.
    case system
    case fixed(PHTVInterfaceLanguage)

    static var allCases: [Self] {
        [.system] + PHTVInterfaceLanguage.allCases.map { .fixed($0) }
    }

    var id: String {
        switch self {
        case .system: return "system"
        case .fixed(let language): return language.rawValue
        }
    }
}

extension PHTVInterfaceLanguageChoice {
    /// "Theo macOS (English)", "Tiếng Việt" or "English".
    func title(systemLanguage: PHTVInterfaceLanguage) -> String {
        switch self {
        case .system:
            return L("Theo macOS (\(systemLanguage.nativeName))")
        case .fixed(let language):
            return language.nativeName
        }
    }
}

/// System Settings › General › Language & Region, where macOS also lists
/// a language for each app.
let phtvLanguageAndRegionSettingsURL = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension")

/// System Settings › Keyboard, which holds the input sources and the text
/// replacements of macOS.
let phtvKeyboardSettingsURL = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")

/// PHTV keeps its language where macOS keeps every app's own language: the
/// `AppleLanguages` value in PHTV's defaults. System Settings › General ›
/// Language & Region › Applications writes the same value, so the two
/// places always agree, and system parts such as Sparkle and the standard
/// panels follow it from the next launch. PHTV's own text switches at once:
/// every string is looked up with the chosen language's locale.
enum PHTVLocalization {
    static let appleLanguagesKey = "AppleLanguages"
    /// 3.7.18 kept the choice under its own key.
    static let legacyLanguageKey = "PHTVInterfaceLanguage"
    static let migrationKey = "PHTVInterfaceLanguageMigrated"
    /// People whose Mac lists neither language get English: they are more
    /// likely to read it than Vietnamese.
    static let fallbackLanguage: PHTVInterfaceLanguage = .english

    private static let state = OSAllocatedUnfairLock(initialState: resolvedLanguage())

    /// The language every L() call uses right now.
    static var language: PHTVInterfaceLanguage {
        state.withLock { $0 }
    }

    static func choice(
        defaults: UserDefaults = .standard,
        domain: String? = Bundle.main.bundleIdentifier
    ) -> PHTVInterfaceLanguageChoice {
        fixedLanguage(defaults: defaults, domain: domain).map { .fixed($0) } ?? .system
    }

    /// The language set for PHTV alone, in the app or in System Settings.
    static func fixedLanguage(
        defaults: UserDefaults = .standard,
        domain: String? = Bundle.main.bundleIdentifier
    ) -> PHTVInterfaceLanguage? {
        // Read PHTV's own domain only: a plain lookup would fall through to
        // the whole Mac's language list.
        guard let domain,
              let identifiers = defaults.persistentDomain(forName: domain)?[appleLanguagesKey] as? [String],
              !identifiers.isEmpty else {
            return nil
        }
        return identifiers.lazy.compactMap(PHTVInterfaceLanguage.init(identifier:)).first ?? fallbackLanguage
    }

    /// The first of the person's preferred languages that PHTV ships in.
    static func systemLanguage(
        preferredLanguages: [String] = globalPreferredLanguages()
    ) -> PHTVInterfaceLanguage {
        preferredLanguages.lazy.compactMap(PHTVInterfaceLanguage.init(identifier:)).first ?? fallbackLanguage
    }

    /// The Mac's language list, without PHTV's own setting on top.
    static func globalPreferredLanguages() -> [String] {
        // Locale.preferredLanguages would include PHTV's own choice.
        CFPreferencesCopyValue(
            appleLanguagesKey as CFString,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        ) as? [String] ?? Locale.preferredLanguages
    }

    static func resolvedLanguage(
        defaults: UserDefaults = .standard,
        domain: String? = Bundle.main.bundleIdentifier
    ) -> PHTVInterfaceLanguage {
        fixedLanguage(defaults: defaults, domain: domain) ?? systemLanguage()
    }

    /// Saves the choice where macOS keeps per-app languages.
    static func setChoice(_ choice: PHTVInterfaceLanguageChoice, defaults: UserDefaults = .standard) {
        switch choice {
        case .system:
            defaults.removeObject(forKey: appleLanguagesKey)
        case .fixed(let language):
            defaults.set([language.rawValue], forKey: appleLanguagesKey)
        }
    }

    /// Reads the saved choice again and uses it for every string from now on.
    @discardableResult
    static func refresh() -> PHTVInterfaceLanguage {
        let language = resolvedLanguage()
        state.withLock { $0 = language }
        return language
    }

    /// Runs once per Mac user. People who used PHTV before it followed the
    /// macOS language keep the language they already saw.
    static func migrateIfNeeded(
        defaults: UserDefaults = .standard,
        domain: String? = Bundle.main.bundleIdentifier,
        isExistingInstall: Bool
    ) {
        guard !defaults.bool(forKey: migrationKey) else { return }
        defer { defaults.set(true, forKey: migrationKey) }

        let legacy = defaults.string(forKey: legacyLanguageKey).flatMap(PHTVInterfaceLanguage.init(identifier:))
        defaults.removeObject(forKey: legacyLanguageKey)
        guard fixedLanguage(defaults: defaults, domain: domain) == nil else { return }

        if let legacy {
            setChoice(.fixed(legacy), defaults: defaults)
        } else if isExistingInstall {
            setChoice(.fixed(.vietnamese), defaults: defaults)
        }
    }

    /// Looks the text up in the given language.
    static func string(_ resource: LocalizedStringResource, in language: PHTVInterfaceLanguage) -> String {
        var resource = resource
        resource.locale = language.locale
        return String(localized: resource)
    }

    /// Looks up a key that comes from data, such as an enum's raw value.
    static func translate(_ key: String, to language: PHTVInterfaceLanguage) -> String {
        string(LocalizedStringResource(String.LocalizationValue(stringLiteral: key)), in: language)
    }
}

/// Interface text in the current language. Write the Vietnamese text as a
/// literal, with values interpolated (`L("Đã xoá \(count) mục")`), so Xcode
/// adds it to the String Catalog by itself.
func L(_ resource: LocalizedStringResource) -> String {
    PHTVLocalization.string(resource, in: PHTVLocalization.language)
}

/// Interface text whose Vietnamese key is only known at run time. Add the
/// key to the String Catalog by hand: Xcode cannot find it in the code.
func L(key: String) -> String {
    PHTVLocalization.translate(key, to: PHTVLocalization.language)
}

/// Observable copy of the language so windows redraw when it changes,
/// whether it changed in PHTV or in System Settings.
@MainActor
@Observable
final class PHTVLanguageModel {
    static let shared = PHTVLanguageModel()

    static let didChangeNotification = Notification.Name("PHTVInterfaceLanguageDidChange")

    private(set) var language: PHTVInterfaceLanguage
    private(set) var choice: PHTVInterfaceLanguageChoice
    /// What "follow macOS" means on this Mac right now.
    private(set) var systemLanguage: PHTVInterfaceLanguage

    @ObservationIgnored private let appleLanguagesObserver = PHTVAppleLanguagesObserver()
    @ObservationIgnored private var localeObserver: NSObjectProtocol?

    private init() {
        language = PHTVLocalization.refresh()
        choice = PHTVLocalization.choice()
        systemLanguage = PHTVLocalization.systemLanguage()
        localeObserver = NotificationCenter.default.addObserver(
            forName: NSLocale.currentLocaleDidChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                PHTVLanguageModel.shared.refresh()
            }
        }
    }

    func select(_ newChoice: PHTVInterfaceLanguageChoice) {
        PHTVLocalization.setChoice(newChoice)
        refresh()
    }

    func refresh() {
        let newChoice = PHTVLocalization.choice()
        let newSystemLanguage = PHTVLocalization.systemLanguage()
        let newLanguage = PHTVLocalization.refresh()
        if choice != newChoice { choice = newChoice }
        if systemLanguage != newSystemLanguage { systemLanguage = newSystemLanguage }
        guard newLanguage != language else { return }
        language = newLanguage
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }
}

/// Notices when System Settings changes PHTV's language, or the Mac's.
private final class PHTVAppleLanguagesObserver: NSObject {
    override init() {
        super.init()
        UserDefaults.standard.addObserver(self, forKeyPath: PHTVLocalization.appleLanguagesKey, options: [.new], context: nil)
    }

    deinit {
        UserDefaults.standard.removeObserver(self, forKeyPath: PHTVLocalization.appleLanguagesKey)
    }

    override func observeValue(
        forKeyPath keyPath: String?,
        of object: Any?,
        change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        Task { @MainActor in
            PHTVLanguageModel.shared.refresh()
        }
    }
}
