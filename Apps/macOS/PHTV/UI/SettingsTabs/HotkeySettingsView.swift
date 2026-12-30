//
//  HotkeySettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Observation
import SwiftUI

/// Every key PHTV listens to. The shortcuts of a tool are set on its own page;
/// here they are only listed.
struct HotkeySettingsView: View {
    @Environment(AppState.self) private var appState
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsPage {
            switchCard
            whileTypingCard
            toolsCard
        }
    }

    // MARK: Vietnamese/English

    private var switchCard: some View {
        SettingsCard(L("Chuyển Việt/Anh")) {
            SettingsShortcutRow(
                title: L("Phím tắt chính"),
                shortcut: appState.switchShortcut,
                onRecord: { appState.setSwitchShortcut($0) },
                onClear: { appState.setSwitchShortcut(nil) }
            )
            SettingsDivider()
            SettingsShortcutRow(
                title: L("Phím tắt phụ"),
                shortcut: appState.secondSwitchShortcut,
                onRecord: { appState.setSecondSwitchShortcut($0) },
                onClear: { appState.setSecondSwitchShortcut(nil) }
            )
            SettingsDivider()
            SettingsToggleRow(title: L("Phát âm thanh khi chuyển"), isOn: bindable.beepOnModeSwitch)
            if appState.beepOnModeSwitch {
                SettingsDivider()
                SettingsSliderRow(
                    title: L("Âm lượng"),
                    range: 0...1,
                    step: 0.01,
                    value: bindable.beepVolume,
                    valueText: { String(format: "%.0f%%", $0 * 100) },
                    onEditingChanged: { isEditing in
                        guard !isEditing, appState.beepVolume > 0 else { return }
                        BeepManager.shared.play(volume: appState.beepVolume)
                    }
                )
            }
        }
    }

    // MARK: While typing

    private var whileTypingCard: some View {
        SettingsCard(L("Trong lúc gõ")) {
            SettingsToggleRow(
                title: L("Khôi phục ký tự gốc"),
                caption: L("Nhấn phím để “việt” trở lại “vieetj”"),
                isOn: bindable.restoreOnEscape
            )
            if appState.restoreOnEscape {
                SettingsDivider()
                SettingsSegmentedRow(title: L("Phím khôi phục"), selection: bindable.restoreKey) {
                    ForEach(RestoreKey.allCases) { key in
                        Text(key == .esc ? key.symbol : "\(key.symbol) \(key.displayName)").tag(key)
                    }
                }
                if restoreKeyIsInSwitchShortcut {
                    SettingsWarning(L("Phím khôi phục trùng với phím tắt chuyển Việt/Anh"))
                }
            }
            SettingsDivider()
            SettingsToggleRow(
                title: L("Tạm dừng gõ tiếng Việt"),
                caption: L("Giữ phím để gõ tiếng Anh, thả ra là gõ tiếng Việt tiếp"),
                isOn: bindable.pauseKeyEnabled
            )
            if appState.pauseKeyEnabled {
                SettingsDivider()
                SettingsSegmentedRow(title: L("Phím tạm dừng"), selection: pauseKey) {
                    ForEach([RestoreKey.option, .control]) { key in
                        Text("\(key.symbol) \(key.displayName)").tag(key)
                    }
                }
                if appState.restoreOnEscape, appState.restoreKey == pauseKey.wrappedValue {
                    SettingsWarning(L("Phím tạm dừng trùng với phím khôi phục"))
                }
                if pauseKeyIsInSwitchShortcut {
                    SettingsWarning(L("Phím tạm dừng trùng với phím tắt chuyển Việt/Anh"))
                }
            }
        }
    }

    /// The pause key is one of the modifiers the restore key can be, too.
    private var pauseKey: Binding<RestoreKey> {
        Binding(
            get: { RestoreKey.from(keyCode: Int(appState.pauseKey)) },
            set: { key in
                appState.pauseKey = UInt16(key.rawValue)
                appState.pauseKeyName = key.displayName
            }
        )
    }

    private var restoreKeyIsInSwitchShortcut: Bool {
        isInSwitchShortcut(appState.restoreKey)
    }

    private var pauseKeyIsInSwitchShortcut: Bool {
        isInSwitchShortcut(pauseKey.wrappedValue)
    }

    private func isInSwitchShortcut(_ key: RestoreKey) -> Bool {
        switch key {
        case .esc:
            false
        case .option:
            appState.switchKeyOption || appState.switchKey2Option
                || key.keyCodes.contains(Int(appState.switchKeyCode))
                || key.keyCodes.contains(Int(appState.switchKey2KeyCode))
        case .control:
            appState.switchKeyControl || appState.switchKey2Control
                || key.keyCodes.contains(Int(appState.switchKeyCode))
                || key.keyCodes.contains(Int(appState.switchKey2KeyCode))
        }
    }

    // MARK: Tools

    private var toolsCard: some View {
        SettingsCard(L("Mở tiện ích")) {
            SettingsLinkRow(
                title: SettingsTab.phtvPicker.title,
                value: (appState.enableEmojiHotkey ? appState.pickerShortcut : nil) ?? L("Chưa đặt")
            ) {
                appState.requestedSettingsTab = .phtvPicker
            }
            SettingsDivider()
            SettingsLinkRow(
                title: SettingsTab.clipboardHistory.title,
                value: (appState.enableClipboardHistory ? appState.clipboardShortcut : nil) ?? L("Chưa đặt")
            ) {
                appState.requestedSettingsTab = .clipboardHistory
            }
        }
    }
}

#Preview {
    HotkeySettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 700)
}
