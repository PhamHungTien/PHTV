//
//  PHTVPickerSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Observation
import SwiftUI

/// The panel for emoji, GIFs and stickers.
struct PHTVPickerSettingsView: View {
    @Environment(AppState.self) private var appState
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsPage {
            SettingsCard {
                SettingsActionRow(
                    title: "PHTV Picker",
                    caption: L("Bảng chọn emoji, GIF và sticker, mở ngay cạnh chỗ đang gõ"),
                    button: L("Mở"),
                    action: { EmojiHotkeyBridge.openEmojiPicker() }
                )
                SettingsDivider()
                SettingsToggleRow(title: L("Mở bằng phím tắt"), isOn: bindable.enableEmojiHotkey)
                if appState.enableEmojiHotkey {
                    SettingsDivider()
                    SettingsShortcutRow(
                        title: L("Tổ hợp phím"),
                        needsModifier: true,
                        shortcut: appState.pickerShortcut,
                        onRecord: { appState.setPickerShortcut($0) },
                        onClear: { appState.setPickerShortcut(nil) }
                    )
                }
            }
            privacyCard
        }
    }

    private var privacyCard: some View {
        SettingsCard(L("Quyền riêng tư GIF & Sticker")) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("Emoji được xử lý hoàn toàn trên máy. Chỉ khi bạn mở hoặc tìm GIF/Sticker, PHTV mới kết nối với Klipy để tải nội dung và đo lượt hiển thị quảng cáo."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 14) {
                    Link(
                        L("Chính sách riêng tư PHTV"),
                        destination: URL(string: "https://github.com/PhamHungTien/PHTV/blob/main/docs/PRIVACY.md")!
                    )
                    Link(
                        L("Chính sách Klipy"),
                        destination: URL(string: "https://klipy.com/support/privacy-policy")!
                    )
                }
            }
            .font(.callout)
            .padding(.vertical, SettingsLayout.rowVerticalPadding)
        }
    }
}

#Preview {
    PHTVPickerSettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 520)
}
