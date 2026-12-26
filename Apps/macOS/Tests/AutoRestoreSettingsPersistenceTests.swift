//
//  AutoRestoreSettingsPersistenceTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class AutoRestoreSettingsPersistenceTests: XCTestCase {
    private let keysUnderTest = [
        UserDefaultsKey.autoRestoreEnglishWord,
        UserDefaultsKey.autoRestoreEnglishWordMode,
        UserDefaultsKey.restoreIfWrongSpelling,
        UserDefaultsKey.allowConsonantZFWJ,
        UserDefaultsKey.quickTelex,
        UserDefaultsKey.menuBarIconSize,
        UserDefaultsKey.switchKeyStatus,
        UserDefaultsKey.useVietnameseMenubarIcon,
        UserDefaultsKey.menuBarIconSwitchedToV
    ]

    private var savedValues: [String: Any] = [:]

    override func setUp() {
        super.setUp()

        let defaults = UserDefaults.standard
        savedValues.removeAll()

        for key in keysUnderTest {
            if let value = defaults.persistedObject(forKey: key) {
                savedValues[key] = value
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }

    override func tearDown() async throws {
        let defaults = UserDefaults.standard

        for key in keysUnderTest {
            defaults.removeObject(forKey: key)
        }

        for (key, value) in savedValues {
            defaults.set(value, forKey: key)
        }

        await MainActor.run {
            AppState.shared.loadSettings()
        }

        try await super.tearDown()
    }

    func testNonVietnameseModePersistsOnLoad() async {
        let defaults = UserDefaults.standard
        defaults.set(true, forKey: UserDefaultsKey.autoRestoreEnglishWord)
        defaults.set(AutoRestoreEnglishMode.nonVietnamese.rawValue, forKey: UserDefaultsKey.autoRestoreEnglishWordMode)
        defaults.set(true, forKey: UserDefaultsKey.restoreIfWrongSpelling)

        let persistedMode = await MainActor.run { () -> AutoRestoreEnglishMode in
            let state = InputMethodState()
            state.isLoadingSettings = true
            state.loadSettings()
            state.isLoadingSettings = false

            return state.autoRestoreEnglishWordMode
        }

        XCTAssertEqual(persistedMode, .nonVietnamese)
        XCTAssertEqual(
            defaults.integer(forKey: UserDefaultsKey.autoRestoreEnglishWordMode),
            AutoRestoreEnglishMode.nonVietnamese.rawValue
        )
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.restoreIfWrongSpelling))
    }

    func testSaveSettingsPreservesNonVietnameseModeAndFlushesUIChanges() async {
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: UserDefaultsKey.quickTelex)
        defaults.set(18.0, forKey: UserDefaultsKey.menuBarIconSize)
        defaults.set(true, forKey: UserDefaultsKey.autoRestoreEnglishWord)
        defaults.set(AutoRestoreEnglishMode.nonVietnamese.rawValue, forKey: UserDefaultsKey.autoRestoreEnglishWordMode)
        defaults.set(true, forKey: UserDefaultsKey.restoreIfWrongSpelling)

        let states = await MainActor.run { () -> (InputMethodState, UIState) in
            let inputState = InputMethodState()
            inputState.isLoadingSettings = true
            inputState.loadSettings()
            inputState.isLoadingSettings = false

            let uiState = UIState()
            uiState.isLoadingSettings = true
            uiState.loadSettings()
            uiState.isLoadingSettings = false

            inputState.quickTelex = true
            uiState.menuBarIconSize = 16.0

            return (inputState, uiState)
        }

        // Input toggles persist immediately; continuous UI preferences remain deferred.
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.quickTelex))
        XCTAssertEqual(defaults.double(forKey: UserDefaultsKey.menuBarIconSize), 18.0)
        XCTAssertEqual(
            defaults.integer(forKey: UserDefaultsKey.autoRestoreEnglishWordMode),
            AutoRestoreEnglishMode.nonVietnamese.rawValue
        )
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.restoreIfWrongSpelling))

        await MainActor.run {
            states.0.saveSettings()
            states.1.saveSettings()
        }

        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.quickTelex))
        XCTAssertEqual(defaults.double(forKey: UserDefaultsKey.menuBarIconSize), 16.0)
        XCTAssertEqual(
            defaults.integer(forKey: UserDefaultsKey.autoRestoreEnglishWordMode),
            AutoRestoreEnglishMode.nonVietnamese.rawValue
        )
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.restoreIfWrongSpelling))
    }

    func testWindowCloseFlushPreservesNonVietnameseMode() async {
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: UserDefaultsKey.quickTelex)
        defaults.set(18.0, forKey: UserDefaultsKey.menuBarIconSize)
        defaults.set(true, forKey: UserDefaultsKey.autoRestoreEnglishWord)
        defaults.set(AutoRestoreEnglishMode.nonVietnamese.rawValue, forKey: UserDefaultsKey.autoRestoreEnglishWordMode)
        defaults.set(true, forKey: UserDefaultsKey.restoreIfWrongSpelling)

        await MainActor.run {
            let appState = AppState.shared
            appState.loadSettings()

            appState.quickTelex = true
            appState.uiState.menuBarIconSize = 16.0

            appState.flushPendingSettingsForWindowClose()
        }

        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.quickTelex))
        XCTAssertEqual(defaults.double(forKey: UserDefaultsKey.menuBarIconSize), 16.0)
        XCTAssertEqual(
            defaults.integer(forKey: UserDefaultsKey.autoRestoreEnglishWordMode),
            AutoRestoreEnglishMode.nonVietnamese.rawValue
        )
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.restoreIfWrongSpelling))
    }

    func testLegacyWrongSpellingPreferenceMigratesToNonVietnameseMode() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: UserDefaultsKey.autoRestoreEnglishWordMode)
        defaults.set(true, forKey: UserDefaultsKey.restoreIfWrongSpelling)

        XCTAssertEqual(defaults.autoRestoreEnglishMode(), .nonVietnamese)
    }

    func testDisablingAutoRestorePreservesModeAndDisablesFallbackAcrossReload() async {
        await MainActor.run {
            let state = InputMethodState()
            state.autoRestoreEnglishWordMode = .nonVietnamese
            state.autoRestoreEnglishWord = false
            let defaults = UserDefaults.standard
            XCTAssertFalse(defaults.bool(forKey: UserDefaultsKey.restoreIfWrongSpelling))

            let reloaded = InputMethodState()
            reloaded.isLoadingSettings = true
            reloaded.loadSettings()
            reloaded.isLoadingSettings = false
            XCTAssertFalse(reloaded.autoRestoreEnglishWord)
            XCTAssertEqual(reloaded.autoRestoreEnglishWordMode, .nonVietnamese)

            reloaded.autoRestoreEnglishWord = true
            XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.restoreIfWrongSpelling))
            reloaded.autoRestoreEnglishWordMode = .englishOnly
            XCTAssertFalse(defaults.bool(forKey: UserDefaultsKey.restoreIfWrongSpelling))
            XCTAssertEqual(defaults.autoRestoreEnglishMode(), .englishOnly)
        }
    }

    func testFirstConsonantToggleAfterObserverSetupPersists() async throws {
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: UserDefaultsKey.allowConsonantZFWJ)

        let state = await MainActor.run { () -> InputMethodState in
            let state = InputMethodState()
            state.isLoadingSettings = true
            state.loadSettings()
            state.isLoadingSettings = false
            state.setupObservers()
            state.allowConsonantZFWJ = true
            return state
        }

        _ = state
        try await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.allowConsonantZFWJ))
    }

    func testConsonantToggleSurvivesImmediateRuntimeReload() async {
        await MainActor.run {
            let defaults = UserDefaults.standard
            defaults.set(false, forKey: UserDefaultsKey.allowConsonantZFWJ)
            let appState = AppState.shared
            appState.loadSettings()

            for enabled in [true, false, true] {
                appState.allowConsonantZFWJ = enabled
                // Reload in the same actor turn, before a deferred commit can run.
                appState.refreshFromRuntime()
                XCTAssertEqual(appState.allowConsonantZFWJ, enabled)
                XCTAssertEqual(defaults.bool(forKey: UserDefaultsKey.allowConsonantZFWJ), enabled)
            }
        }
    }

    func testFirstConsonantTogglePostsSettingsChangedNotification() async throws {
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: UserDefaultsKey.allowConsonantZFWJ)

        let notificationExpectation = XCTNSNotificationExpectation(
            name: NotificationName.phtvSettingsChanged
        )

        let state = await MainActor.run { () -> InputMethodState in
            let state = InputMethodState()
            state.isLoadingSettings = true
            state.loadSettings()
            state.isLoadingSettings = false
            state.setupObservers()
            state.allowConsonantZFWJ = true
            return state
        }

        _ = state
        await fulfillment(of: [notificationExpectation], timeout: 0.3)
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.allowConsonantZFWJ))
    }

    func testFirstConsonantToggleUpdatesRuntimeSettingAfterCommit() async throws {
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: UserDefaultsKey.allowConsonantZFWJ)
        PHTVEngineRuntimeFacade.setAllowConsonantZFWJ(0)

        let state = await MainActor.run { () -> InputMethodState in
            let state = InputMethodState()
            state.isLoadingSettings = true
            state.loadSettings()
            state.isLoadingSettings = false
            state.setupObservers()
            state.allowConsonantZFWJ = true
            return state
        }

        _ = state
        try await Task.sleep(nanoseconds: 80_000_000)
        _ = PHTVManager.loadRuntimeSettingsFromUserDefaults()

        XCTAssertEqual(PHTVEngineRuntimeFacade.allowConsonantZFWJ(), 1)
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.allowConsonantZFWJ))
    }

    func testMenubarIconToggleSurvivesImmediateRuntimeReload() async {
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: UserDefaultsKey.useVietnameseMenubarIcon)

        await MainActor.run {
            let appState = AppState.shared
            appState.loadSettings()
            appState.useVietnameseMenubarIcon = true
        }

        try? await Task.sleep(nanoseconds: 50_000_000)

        let persistedValue = await MainActor.run { () -> Bool in
            let appState = AppState.shared
            appState.refreshFromRuntime()
            return appState.useVietnameseMenubarIcon
        }

        XCTAssertTrue(persistedValue)
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.useVietnameseMenubarIcon))
    }

    /// Older versions saved the star for everyone: V replaces it once, and a
    /// star chosen after that stays.
    func testLetterVReplacesTheSavedStarOnce() async {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: UserDefaultsKey.menuBarIconSwitchedToV)
        defaults.set(false, forKey: UserDefaultsKey.useVietnameseMenubarIcon)
        await MainActor.run {
            let updated = UIState()
            updated.isLoadingSettings = true
            updated.loadSettings()
            XCTAssertTrue(updated.useVietnameseMenubarIcon)
        }
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.useVietnameseMenubarIcon))

        defaults.set(false, forKey: UserDefaultsKey.useVietnameseMenubarIcon)
        await MainActor.run {
            let next = UIState()
            next.isLoadingSettings = true
            next.loadSettings()
            XCTAssertFalse(next.useVietnameseMenubarIcon)
        }
    }

    func testFirstSwitchHotkeyChangeAfterObserverSetupPersists() async throws {
        let defaults = UserDefaults.standard
        defaults.set(Defaults.defaultSwitchKeyStatus, forKey: UserDefaultsKey.switchKeyStatus)

        let state = await MainActor.run { () -> UIState in
            let state = UIState()
            state.isLoadingSettings = true
            state.loadSettings()
            state.isLoadingSettings = false
            state.setupObservers()
            state.switchKeyOption = true
            return state
        }

        let expectedStatus = await MainActor.run { state.encodeSwitchKeyStatus() }
        _ = state
        try await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertEqual(defaults.integer(forKey: UserDefaultsKey.switchKeyStatus), expectedStatus)
    }
}
