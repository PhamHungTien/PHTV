//
//  AppState+Shortcuts.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit

/// The shortcuts of PHTV as Settings shows and records them. A shortcut that is
/// not set is nil.
@MainActor
extension AppState {
    // MARK: Vietnamese/English

    var switchShortcut: String? {
        guard switchKeyCode != KeyCode.noKey || switchKeyControl || switchKeyOption
                || switchKeyCommand || switchKeyShift || switchKeyFn else { return nil }
        return HotkeyFormatter.switchHotkeyString(
            control: switchKeyControl, leftControl: switchKeyLeftControl, rightControl: switchKeyRightControl,
            option: switchKeyOption, leftOption: switchKeyLeftOption, rightOption: switchKeyRightOption,
            shift: switchKeyShift, leftShift: switchKeyLeftShift, rightShift: switchKeyRightShift,
            command: switchKeyCommand, leftCommand: switchKeyLeftCommand, rightCommand: switchKeyRightCommand,
            fn: switchKeyFn, keyCode: switchKeyCode, keyName: switchKeyName
        )
    }

    /// nil clears it.
    func setSwitchShortcut(_ shortcut: RecordedShortcut?) {
        let sides = RecordedShortcut.Side.self
        switchKeyCode = shortcut?.keyCode ?? KeyCode.noKey
        switchKeyControl = shortcut?.modifiers.contains(.control) ?? false
        switchKeyOption = shortcut?.modifiers.contains(.option) ?? false
        switchKeyCommand = shortcut?.modifiers.contains(.command) ?? false
        switchKeyShift = shortcut?.modifiers.contains(.shift) ?? false
        switchKeyFn = shortcut?.modifiers.contains(.function) ?? false
        switchKeyLeftControl = shortcut?.pressed(sides.leftControl) ?? false
        switchKeyRightControl = shortcut?.pressed(sides.rightControl) ?? false
        switchKeyLeftOption = shortcut?.pressed(sides.leftOption) ?? false
        switchKeyRightOption = shortcut?.pressed(sides.rightOption) ?? false
        switchKeyLeftCommand = shortcut?.pressed(sides.leftCommand) ?? false
        switchKeyRightCommand = shortcut?.pressed(sides.rightCommand) ?? false
        switchKeyLeftShift = shortcut?.pressed(sides.leftShift) ?? false
        switchKeyRightShift = shortcut?.pressed(sides.rightShift) ?? false
        switchKeyName = shortcut.map { SettingsHotkeyKeyNameResolver.name(for: $0.keyCode) }
            ?? KeyCode.modifierOnlyDisplayName
    }

    var secondSwitchShortcut: String? {
        guard switchKey2KeyCode != KeyCode.noKey || switchKey2Control || switchKey2Option
                || switchKey2Command || switchKey2Shift || switchKey2Fn else { return nil }
        return HotkeyFormatter.switchHotkeyString(
            control: switchKey2Control, leftControl: switchKey2LeftControl, rightControl: switchKey2RightControl,
            option: switchKey2Option, leftOption: switchKey2LeftOption, rightOption: switchKey2RightOption,
            shift: switchKey2Shift, leftShift: switchKey2LeftShift, rightShift: switchKey2RightShift,
            command: switchKey2Command, leftCommand: switchKey2LeftCommand, rightCommand: switchKey2RightCommand,
            fn: switchKey2Fn, keyCode: switchKey2KeyCode, keyName: switchKey2Name
        )
    }

    /// nil clears it.
    func setSecondSwitchShortcut(_ shortcut: RecordedShortcut?) {
        let sides = RecordedShortcut.Side.self
        switchKey2KeyCode = shortcut?.keyCode ?? KeyCode.noKey
        switchKey2Control = shortcut?.modifiers.contains(.control) ?? false
        switchKey2Option = shortcut?.modifiers.contains(.option) ?? false
        switchKey2Command = shortcut?.modifiers.contains(.command) ?? false
        switchKey2Shift = shortcut?.modifiers.contains(.shift) ?? false
        switchKey2Fn = shortcut?.modifiers.contains(.function) ?? false
        switchKey2LeftControl = shortcut?.pressed(sides.leftControl) ?? false
        switchKey2RightControl = shortcut?.pressed(sides.rightControl) ?? false
        switchKey2LeftOption = shortcut?.pressed(sides.leftOption) ?? false
        switchKey2RightOption = shortcut?.pressed(sides.rightOption) ?? false
        switchKey2LeftCommand = shortcut?.pressed(sides.leftCommand) ?? false
        switchKey2RightCommand = shortcut?.pressed(sides.rightCommand) ?? false
        switchKey2LeftShift = shortcut?.pressed(sides.leftShift) ?? false
        switchKey2RightShift = shortcut?.pressed(sides.rightShift) ?? false
        switchKey2Name = shortcut.map { SettingsHotkeyKeyNameResolver.name(for: $0.keyCode) }
            ?? KeyCode.modifierOnlyDisplayName
    }

    // MARK: Picker and Clipboard

    var pickerShortcut: String? {
        panelShortcut(keyCode: emojiHotkeyKeyCode, modifiers: emojiHotkeyModifiers)
    }

    /// nil clears it.
    func setPickerShortcut(_ shortcut: RecordedShortcut?) {
        let hotkey = Self.panelHotkey(shortcut)
        emojiHotkeyKeyCode = hotkey.keyCode
        emojiHotkeyModifiers = NSEvent.ModifierFlags(rawValue: hotkey.modifiersRaw)
    }

    var clipboardShortcut: String? {
        panelShortcut(keyCode: clipboardHotkeyKeyCode, modifiers: clipboardHotkeyModifiers)
    }

    /// nil clears it.
    func setClipboardShortcut(_ shortcut: RecordedShortcut?) {
        let hotkey = Self.panelHotkey(shortcut)
        clipboardHotkeyKeyCode = hotkey.keyCode
        clipboardHotkeyModifiers = NSEvent.ModifierFlags(rawValue: hotkey.modifiersRaw)
    }

    /// The two panels keep the side of a modifier in the same number as the modifier.
    private static func panelHotkey(_ shortcut: RecordedShortcut?) -> PHTVHotkeyModifierOnlyNormalizer.Hotkey {
        guard let shortcut else { return .init(keyCode: KeyCode.noKey, modifiersRaw: 0) }
        return PHTVHotkeyModifierOnlyNormalizer.normalized(
            keyCode: shortcut.keyCode,
            modifiersRaw: UInt(shortcut.modifiers.rawValue) | UInt(shortcut.rawFlags & RecordedShortcut.Side.all)
        )
    }

    private func panelShortcut(keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> String? {
        guard !PHTVHotkeyModifierOnlyNormalizer.isCleared(keyCode: keyCode, modifiersRaw: modifiers.rawValue) else {
            return nil
        }
        let sides = RecordedShortcut.Side.self
        let raw = UInt64(modifiers.rawValue)
        return HotkeyFormatter.switchHotkeyString(
            control: modifiers.contains(.control),
            leftControl: raw & sides.leftControl != 0, rightControl: raw & sides.rightControl != 0,
            option: modifiers.contains(.option),
            leftOption: raw & sides.leftOption != 0, rightOption: raw & sides.rightOption != 0,
            shift: modifiers.contains(.shift),
            leftShift: raw & sides.leftShift != 0, rightShift: raw & sides.rightShift != 0,
            command: modifiers.contains(.command),
            leftCommand: raw & sides.leftCommand != 0, rightCommand: raw & sides.rightCommand != 0,
            fn: modifiers.contains(.function),
            keyCode: keyCode, keyName: SettingsHotkeyKeyNameResolver.name(for: keyCode)
        )
    }
}
