//
//  PanelShortcutTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import XCTest
@testable import PHTV

/// The shortcuts of the Picker and the Clipboard as Settings records them.
@MainActor
final class PanelShortcutTests: XCTestCase {
    private let keys = [
        UserDefaultsKey.emojiHotkeyKeyCode, UserDefaultsKey.emojiHotkeyModifiers, UserDefaultsKey.enableEmojiHotkey,
        UserDefaultsKey.clipboardHotkeyKeyCode, UserDefaultsKey.clipboardHotkeyModifiers,
    ]
    private var saved: [String: Any] = [:]

    override func setUp() async throws {
        try await super.setUp()
        let defaults = UserDefaults.standard
        saved = Dictionary(uniqueKeysWithValues: keys.compactMap { key in defaults.object(forKey: key).map { (key, $0) } })
    }

    override func tearDown() async throws {
        let defaults = UserDefaults.standard
        for key in keys {
            if let value = saved[key] { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
        }
        PHTVManager.loadEmojiHotkeySettingsFromDefaults()
        try await super.tearDown()
    }

    /// Up to 3.7.27 a default took the place of the missing modifier, so ⌘ or
    /// ⌃ on its own opened the panel after its shortcut had been cleared.
    func testAClearedShortcutStaysCleared() {
        let defaults = UserDefaults.standard
        for (keyCodeKey, modifiersKey) in [(keys[0], keys[1]), (keys[3], keys[4])] {
            defaults.set(Int(KeyCode.noKey), forKey: keyCodeKey)
            defaults.set(0, forKey: modifiersKey)
        }

        let macros = MacroState()
        macros.isLoadingSettings = true
        macros.loadSettings()
        XCTAssertEqual(macros.emojiHotkeyKeyCode, KeyCode.noKey)
        XCTAssertEqual(macros.emojiHotkeyModifiersRaw, 0)
        let clipboard = ClipboardHistoryState()
        clipboard.isLoadingSettings = true
        clipboard.loadSettings()
        XCTAssertEqual(clipboard.clipboardHotkeyKeyCode, KeyCode.noKey)
        XCTAssertEqual(clipboard.clipboardHotkeyModifiersRaw, 0)

        defaults.set(true, forKey: UserDefaultsKey.enableEmojiHotkey)
        PHTVManager.loadEmojiHotkeySettingsFromDefaults()
        XCTAssertEqual(PHTVEngineRuntimeFacade.emojiHotkeyModifiers(), 0)
        XCTAssertEqual(defaults.integer(forKey: UserDefaultsKey.emojiHotkeyModifiers), 0)
    }

    func testAKeyStillGetsItsDefaultModifier() {
        let defaults = UserDefaults.standard
        defaults.set(Int(KeyCode.eKey), forKey: UserDefaultsKey.emojiHotkeyKeyCode)
        defaults.set(0, forKey: UserDefaultsKey.emojiHotkeyModifiers)
        let macros = MacroState()
        macros.isLoadingSettings = true
        macros.loadSettings()
        XCTAssertEqual(macros.emojiHotkeyModifiersRaw, Int(NSEvent.ModifierFlags.command.rawValue))
    }

    func testWhatSettingsShows() {
        let state = AppState.shared
        let (keyCode, modifiers) = (state.emojiHotkeyKeyCode, state.emojiHotkeyModifiers)
        defer { (state.emojiHotkeyKeyCode, state.emojiHotkeyModifiers) = (keyCode, modifiers) }

        state.setPickerShortcut(RecordedShortcut(keyCode: KeyCode.eKey, modifiers: .command, rawFlags: 0x100108))
        XCTAssertEqual(state.pickerShortcut, L("⌘ Trái") + " + E")
        // Fn pressed alone arrives as the key 63 without a modifier.
        state.setPickerShortcut(RecordedShortcut(keyCode: 63, modifiers: [], rawFlags: 0x800100))
        XCTAssertEqual(state.pickerShortcut, "fn")
        state.setPickerShortcut(nil)
        XCTAssertNil(state.pickerShortcut)
    }

    func testAKeyWithoutModifierIsNoShortcutForAPanel() {
        XCTAssertTrue(RecordedShortcut(keyCode: KeyCode.eKey, modifiers: [], rawFlags: 0x100).isKeyWithoutModifier)
        XCTAssertFalse(RecordedShortcut(keyCode: KeyCode.eKey, modifiers: .option, rawFlags: 0x80120).isKeyWithoutModifier)
        XCTAssertFalse(RecordedShortcut(keyCode: 63, modifiers: [], rawFlags: 0x800100).isKeyWithoutModifier)
    }

    func testTheSwitchShortcutIsRecordedWholeAndCleared() {
        let state = AppState.shared
        let status = state.uiState.encodeSwitchKeyStatus()
        let second = state.uiState.encodeSwitchKey2Status()
        defer {
            UserDefaults.standard.set(status, forKey: UserDefaultsKey.switchKeyStatus)
            UserDefaults.standard.set(second, forKey: UserDefaultsKey.switchKey2Status)
            state.uiState.loadSettings()
        }
        let rightOptionZ = RecordedShortcut(keyCode: 6, modifiers: .option, rawFlags: 0x80140)
        state.setSwitchShortcut(rightOptionZ)
        XCTAssertEqual(state.switchShortcut, L("⌥ Phải") + " + Z")
        XCTAssertFalse(state.switchKeyControl || state.switchKeyShift || state.switchKeyLeftOption)
        state.setSwitchShortcut(nil)
        XCTAssertNil(state.switchShortcut)
        XCTAssertFalse(state.switchKeyRightOption)

        state.setSecondSwitchShortcut(rightOptionZ)
        XCTAssertEqual(state.secondSwitchShortcut, L("⌥ Phải") + " + Z")
        state.setSecondSwitchShortcut(nil)
        XCTAssertNil(state.secondSwitchShortcut)
        XCTAssertEqual(state.uiState.encodeSwitchKey2Status(), Int(KeyCode.noKey))
    }
}
