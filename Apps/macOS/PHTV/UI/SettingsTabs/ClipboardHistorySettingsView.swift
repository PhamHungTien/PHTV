//
//  ClipboardHistorySettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Observation
import SwiftUI

/// What was copied, and what is kept for good.
struct ClipboardHistorySettingsView: View {
    @Environment(AppState.self) private var appState
    var manager = ClipboardHistoryManager.shared
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsPage {
            historyCard
            savedItemsCard
        }
    }

    private var historyCard: some View {
        SettingsCard {
            SettingsToggleRow(
                title: L("Lịch sử Clipboard"),
                caption: L("Xem lại và dán những gì đã sao chép"),
                isOn: bindable.enableClipboardHistory
            )
            if appState.enableClipboardHistory {
                SettingsDivider()
                SettingsShortcutRow(
                    title: L("Tổ hợp phím"),
                    needsModifier: true,
                    shortcut: appState.clipboardShortcut,
                    onRecord: { appState.setClipboardShortcut($0) },
                    onClear: { appState.setClipboardShortcut(nil) }
                )
                SettingsDivider()
                SettingsSliderRow(
                    title: L("Số mục tối đa"),
                    range: 10...100,
                    step: 10,
                    value: Binding(
                        get: { Double(appState.clipboardHistoryMaxItems) },
                        set: { appState.clipboardHistoryMaxItems = Int($0) }
                    ),
                    valueText: { String(Int($0)) }
                )
                SettingsDivider()
                SettingsPickerRow(
                    title: L("Tự động xóa mục cũ hơn"),
                    caption: L("Mục đã ghim luôn được giữ lại"),
                    selectedTitle: appState.clipboardHistoryRetention.displayName,
                    selection: bindable.clipboardHistoryRetention
                ) {
                    ForEach(ClipboardHistoryRetention.allCases) { Text($0.displayName).tag($0) }
                }
                SettingsDivider()
                SettingsToggleRow(
                    title: L("Bỏ qua nội dung nhạy cảm"),
                    caption: L("Không lưu mật khẩu và nội dung tạm thời"),
                    isOn: bindable.skipSensitiveClipboardContent
                )
            }
        }
    }

    private var savedItemsCard: some View {
        SettingsCard {
            SettingsRow(
                title: L("Mục đã lưu"),
                caption: L("Nội dung hay dùng, xếp theo nhóm và không bị xoá cùng lịch sử. Lưu trên máy, không mã hoá.")
            ) {
                if !manager.savedLibrary.items.isEmpty {
                    Text(L("\(manager.savedLibrary.items.count) mục"))
                        .foregroundStyle(.secondary)
                }
                Button(L("Mở")) { manager.show(section: .saved) }
                    .buttonStyle(.bordered)
                    .accessibilityLabel(L("Mở Mục đã lưu"))
            }
        }
    }
}

#Preview {
    ClipboardHistorySettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 560)
}
