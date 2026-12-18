//
//  ClipboardHotkeyConfigView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI
import Observation

struct ClipboardHotkeyConfigView: View {
    @Environment(AppState.self) private var appState
    @State private var isRecording = false

    private let modifierOnlyKeyCode: UInt16 = KeyCode.noKey
    private var bindable: Bindable<AppState> { Bindable(appState) }

    private var retentionFootnote: String {
        switch appState.clipboardHistoryRetention {
        case .forever:
            return L("Lịch sử chỉ bị giới hạn bởi số mục tối đa ở trên. Mục đã ghim được giữ vĩnh viễn và không tính vào giới hạn.")
        default:
            let window = appState.clipboardHistoryRetention.displayName.lowercased()
            return L("Mục được sao chép quá %@ sẽ tự động bị xóa. Mục đã ghim được giữ vĩnh viễn cho đến khi bạn bỏ ghim hoặc xoá.", "\(window)")
        }
    }

    private var keyDisplayText: String {
        if isRecording { return L("Nhấn phím...") }
        if appState.clipboardHotkeyKeyCode == modifierOnlyKeyCode && appState.clipboardHotkeyModifiers.isEmpty {
            return L("Chưa đặt")
        }
        return HotkeyFormatter.switchHotkeyString(
            control: appState.clipboardHotkeyModifiers.contains(.control),
            leftControl: (appState.clipboardHotkeyModifiers.rawValue & 0x0001) != 0,
            rightControl: (appState.clipboardHotkeyModifiers.rawValue & 0x2000) != 0,
            option: appState.clipboardHotkeyModifiers.contains(.option),
            leftOption: (appState.clipboardHotkeyModifiers.rawValue & 0x0020) != 0,
            rightOption: (appState.clipboardHotkeyModifiers.rawValue & 0x0040) != 0,
            shift: appState.clipboardHotkeyModifiers.contains(.shift),
            leftShift: (appState.clipboardHotkeyModifiers.rawValue & 0x0002) != 0,
            rightShift: (appState.clipboardHotkeyModifiers.rawValue & 0x0004) != 0,
            command: appState.clipboardHotkeyModifiers.contains(.command),
            leftCommand: (appState.clipboardHotkeyModifiers.rawValue & 0x0008) != 0,
            rightCommand: (appState.clipboardHotkeyModifiers.rawValue & 0x0010) != 0,
            fn: appState.clipboardHotkeyModifiers.contains(.function),
            keyCode: appState.clipboardHotkeyKeyCode,
            keyName: SettingsHotkeyKeyNameResolver.name(for: appState.clipboardHotkeyKeyCode)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Enable toggle
            SettingsToggleRow(
                icon: "doc.on.clipboard.fill",
                iconColor: .accentColor,
                title: L("Bật lịch sử Clipboard"),
                subtitle: L("Lưu lại nội dung đã sao chép và mở nhanh bằng phím tắt"),
                isOn: bindable.enableClipboardHistory
            )

            if appState.enableClipboardHistory {
                Divider()

                // Key Selection - Compact inline row
                SettingsRowLayout {
                    HStack(spacing: 4) {
                        Text(L("Phím tắt"))
                            .font(.body)
                            .foregroundStyle(.primary)
                    }
                    .layoutPriority(1)

                    HStack(spacing: 6) {
                        // Clear button
                        if !isRecording && (appState.clipboardHotkeyKeyCode != modifierOnlyKeyCode || !appState.clipboardHotkeyModifiers.isEmpty) {
                            Button(action: {
                                appState.clipboardHotkeyKeyCode = modifierOnlyKeyCode
                                appState.clipboardHotkeyModifiers = []
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                                    .imageScale(.small)
                            }
                            .buttonStyle(.plain)
                        }

                        // Key capture button
                        Button(action: {
                            isRecording = true
                        }) {
                            SettingsShortcutRecorderLabel(text: keyDisplayText, isRecording: isRecording)
                        }
                        .buttonStyle(SettingsShortcutRecorderButtonStyle(isRecording: isRecording))
                        .background(
                            UnifiedHotkeyEventHandler(
                                isRecording: $isRecording,
                                onCaptured: { keyCode, modifiers, rawFlags in
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        let deviceFlags = rawFlags & (0x0001 | 0x2000 | 0x0002 | 0x0004 | 0x0020 | 0x0040 | 0x0008 | 0x0010)
                                        let combinedRaw = UInt(modifiers.rawValue) | UInt(deviceFlags)
                                        let hotkey = PHTVHotkeyModifierOnlyNormalizer.normalized(
                                            keyCode: keyCode, modifiersRaw: combinedRaw)
                                        appState.clipboardHotkeyKeyCode = hotkey.keyCode
                                        appState.clipboardHotkeyModifiers = NSEvent.ModifierFlags(rawValue: hotkey.modifiersRaw)
                                        isRecording = false
                                    }
                                },
                                onCancelled: {
                                    isRecording = false
                                }
                            )
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, SettingsLayout.rowVerticalPadding)

                Divider()

                // Max items slider
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L("Số mục tối đa"))
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)

                        Spacer()

                        Text("\(appState.clipboardHistoryMaxItems)")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 30, alignment: .trailing)
                    }

                    ContinuousSettingsSlider(
                        value: Binding(
                            get: { Double(appState.clipboardHistoryMaxItems) },
                            set: { appState.clipboardHistoryMaxItems = Int($0) }
                        ),
                        range: 10...100,
                        step: 10
                    )

                    HStack {
                        Text("10")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Text("100")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, SettingsLayout.rowVerticalPadding)

                Divider()

                SettingsToggleRow(
                    icon: "lock.shield",
                    iconColor: .accentColor,
                    title: L("Bỏ qua nội dung nhạy cảm"),
                    subtitle: "",
                    isOn: bindable.skipSensitiveClipboardContent
                )
                .help(L("Khi tắt, lưu cả nội dung nhạy cảm, tạm thời và nội dung từ trình quản lý mật khẩu."))

                Divider()

                SettingsPickerRow(
                    title: L("Tự động xóa mục cũ hơn"),
                    selection: bindable.clipboardHistoryRetention,
                    selectedTitle: appState.clipboardHistoryRetention.displayName
                ) {
                    ForEach(ClipboardHistoryRetention.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .help(retentionFootnote)
            }
        }
    }
}
