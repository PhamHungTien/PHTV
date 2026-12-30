//
//  TypingSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Observation
import SwiftUI

/// How Vietnamese is typed.
struct TypingSettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var isEditingConsonants = false
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsPage {
            if !appState.isTypingPermissionReady {
                StatusCard(runtimeHealth: appState.typingRuntimeHealth)
            }
            methodCard
            spellingCard
            sentenceCard
            quickTypingCard
            keyboardCard
        }
    }

    private var methodCard: some View {
        SettingsCard {
            SettingsPickerRow(
                title: L("Kiểu gõ"),
                selectedTitle: appState.inputMethod.displayName,
                selection: bindable.inputMethod
            ) {
                ForEach(InputMethod.allCases) { Text($0.displayName).tag($0) }
            }
            SettingsDivider()
            SettingsPickerRow(
                title: L("Bảng mã"),
                selectedTitle: appState.codeTable.displayName,
                selection: bindable.codeTable
            ) {
                ForEach(CodeTable.allCases) { Text($0.displayName).tag($0) }
            }
        }
    }

    private var spellingCard: some View {
        SettingsCard(L("Chính tả")) {
            SettingsToggleRow(
                title: L("Kiểm tra chính tả"),
                caption: L("Không thêm dấu vào từ không thể là tiếng Việt"),
                isOn: bindable.checkSpelling
            )
            SettingsDivider()
            SettingsToggleRow(
                title: L("Chính tả mới (oà, uý)"),
                caption: L("Tắt để đặt dấu kiểu cũ: òa, úy"),
                isOn: bindable.useModernOrthography
            )
            SettingsDivider()
            SettingsToggleRow(
                title: L("Tự khôi phục từ tiếng Anh"),
                caption: L("“terminal” vẫn là “terminal”, không thành “tẻminal”"),
                isOn: bindable.autoRestoreEnglishWord
            )
            if appState.autoRestoreEnglishWord {
                SettingsDivider()
                SettingsPickerRow(
                    title: L("Từ được khôi phục"),
                    selectedTitle: appState.autoRestoreEnglishWordMode.title,
                    selection: bindable.autoRestoreEnglishWordMode
                ) {
                    ForEach([AutoRestoreEnglishMode.englishOnly, .nonVietnamese]) { Text($0.title).tag($0) }
                }
            }
            SettingsDivider()
            customConsonantsRow
        }
    }

    private var customConsonantsRow: some View {
        SettingsRow(
            title: L("Phụ âm tùy chỉnh"),
            caption: appState.customConsonants.isEmpty
                ? L("Chưa có phụ âm bổ sung.")
                : L("Gõ được từ bắt đầu bằng \(appState.customConsonants.joined(separator: ", "))")
        ) {
            Button(L("Sửa…")) { isEditingConsonants = true }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!appState.allowConsonantZFWJ)
                .popover(isPresented: $isEditingConsonants, arrowEdge: .bottom) {
                    PHTVCustomConsonantsEditor(entries: bindable.customConsonants)
                        .padding()
                        .frame(width: 320)
                }
            Toggle(L("Phụ âm tùy chỉnh"), isOn: bindable.allowConsonantZFWJ)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }

    private var sentenceCard: some View {
        SettingsCard(L("Viết hoa và dấu chấm")) {
            SettingsToggleRow(title: L("Viết hoa đầu câu"), isOn: bindable.upperCaseFirstChar)
            if appState.upperCaseFirstChar {
                SettingsDivider()
                SettingsRow(title: L("Ứng dụng không viết hoa")) {
                    AddAppMenu(onAdd: appState.addUpperCaseExcludedApp)
                }
                AppList(apps: appState.upperCaseExcludedApps, onRemove: appState.removeUpperCaseExcludedApp) { app in
                    AppRulePicker(
                        name: L("Chọn khi nào tắt viết hoa đầu câu trong ứng dụng này"),
                        title: \UpperCaseExcludeScope.displayName,
                        selection: Binding(
                            get: { app.upperCaseScope },
                            set: { appState.updateUpperCaseExcludedApp(app, scope: $0) }
                        )
                    )
                }
            }
            SettingsDivider()
            SettingsToggleRow(
                title: L("Thêm dấu chấm khi gõ 2 lần phím cách"),
                caption: L("Đổi luôn trong cài đặt bàn phím của macOS"),
                isOn: bindable.doubleSpacePeriodEnabled
            )
        }
    }

    private var quickTypingCard: some View {
        SettingsCard(L("Gõ nhanh")) {
            SettingsToggleRow(
                title: L("Gõ nhanh Telex"),
                caption: "cc → ch, gg → gi, kk → kh, nn → ng, pp → ph, qq → qu, tt → th",
                isOn: bindable.quickTelex
            )
            SettingsDivider()
            SettingsToggleRow(
                title: L("Phụ âm đầu nhanh"),
                caption: "f → ph, j → gi, w → qu",
                isOn: bindable.quickStartConsonant
            )
            SettingsDivider()
            SettingsToggleRow(
                title: L("Phụ âm cuối nhanh"),
                caption: "g → ng, h → nh, k → ch",
                isOn: bindable.quickEndConsonant
            )
        }
    }

    private var keyboardCard: some View {
        SettingsCard(L("Bàn phím")) {
            SettingsToggleRow(
                title: L("Bố cục bàn phím đặc biệt"),
                caption: L("Bật nếu dùng Dvorak, Colemak, AZERTY…"),
                isOn: bindable.performLayoutCompat
            )
        }
    }
}

#Preview {
    TypingSettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 800)
}
