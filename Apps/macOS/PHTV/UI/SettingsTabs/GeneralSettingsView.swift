//
//  GeneralSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Observation
import SwiftUI

/// PHTV as an app: how it looks, starts, updates and keeps its settings.
struct GeneralSettingsView: View {
    @Environment(AppState.self) private var appState
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsPage {
            appCard
            menuBarCard
            updateCard
            SettingsBackupCard()
            ResetCard()
        }
    }

    // MARK: App

    private var appCard: some View {
        SettingsCard {
            languageRow
            SettingsDivider()
            SettingsToggleRow(title: L("Khởi động cùng máy"), isOn: bindable.runOnStartup)
            SettingsDivider()
            SettingsToggleRow(
                title: L("Hiện biểu tượng trên Dock"),
                caption: L("Tắt thì chỉ hiện khi mở Cài đặt"),
                isOn: bindable.showIconOnDock
            )
            SettingsDivider()
            SettingsToggleRow(
                title: L("Cửa sổ Cài đặt luôn ở trên"),
                isOn: bindable.settingsWindowAlwaysOnTop
            )
        }
    }

    private var languageRow: some View {
        let model = PHTVLanguageModel.shared
        return SettingsPickerRow(
            title: StatusBarMenuManager.interfaceLanguageMenuTitle,
            caption: L("Chỉ đổi chữ trên giao diện, không đổi cách gõ"),
            selectedTitle: model.choice.title(systemLanguage: model.systemLanguage),
            selection: Binding(get: { model.choice }, set: { model.select($0) })
        ) {
            ForEach(PHTVInterfaceLanguageChoice.allCases) { choice in
                Text(choice.title(systemLanguage: model.systemLanguage)).tag(choice)
            }
        } footer: {
            Divider()
            // macOS keeps the same choice under General › Language & Region.
            Button(L("Mở Ngôn ngữ & Vùng của macOS…")) {
                guard let url = phtvLanguageAndRegionSettingsURL else { return }
                NSWorkspace.shared.open(url)
            }
        }
    }

    // MARK: Menu bar

    private var menuBarCard: some View {
        SettingsCard(L("Thanh menu")) {
            SettingsToggleRow(
                title: L("Hiển thị biểu tượng chữ V"),
                caption: L("Tắt để dùng ngôi sao khi gõ tiếng Việt"),
                isOn: bindable.useVietnameseMenubarIcon
            )
            SettingsDivider()
            SettingsSliderRow(
                title: L("Kích thước biểu tượng"),
                range: 12...max(12, NSStatusBar.system.thickness - 4),
                step: 0.1,
                value: bindable.menuBarIconSize,
                valueText: { String(format: "%.0f pt", $0) }
            )
        }
    }

    // MARK: Updates

    private var updateCard: some View {
        SettingsCard(L("Cập nhật")) {
            SettingsPickerRow(
                title: L("Kiểm tra cập nhật"),
                selectedTitle: appState.updateCheckFrequency.displayName,
                selection: bindable.updateCheckFrequency
            ) {
                ForEach(UpdateCheckFrequency.allCases) { Text($0.displayName).tag($0) }
            }
            SettingsDivider()
            SettingsToggleRow(title: L("Tự động tải và cài đặt"), isOn: bindable.autoInstallUpdates)
            SettingsDivider()
            SettingsActionRow(
                title: L("Phiên bản \(PHTVBuildInfo.displayVersion)"),
                button: L("Kiểm tra ngay")
            ) {
                // Sparkle answers with its own banner or notification.
                NotificationCenter.default.post(name: NotificationName.sparkleManualCheck, object: nil)
            }
        }
    }
}

// MARK: - Starting over

/// The two steps that cannot be taken back.
private struct ResetCard: View {
    @Environment(AppState.self) private var appState
    @State private var isConfirmingReset = false
    @State private var isConfirmingUninstall = false
    @State private var isUninstalling = false
    @State private var uninstallError: String?

    var body: some View {
        SettingsCard(L("Đặt lại và gỡ bỏ")) {
            SettingsActionRow(
                title: L("Khôi phục mặc định"),
                caption: L("Đưa toàn bộ cài đặt về mặc định"),
                button: L("Khôi phục…"),
                isDestructive: true,
                action: { isConfirmingReset = true }
            )
            .alert(L("Khôi phục mặc định?"), isPresented: $isConfirmingReset) {
                Button(L("Hủy"), role: .cancel) {}
                Button(L("Khôi phục"), role: .destructive) { appState.resetToDefaults() }
            } message: {
                Text(L("Tất cả cài đặt sẽ được đưa về mặc định. Hành động này không thể hoàn tác."))
            }
            SettingsDivider()
            SettingsActionRow(
                title: L("Gỡ cài đặt PHTV"),
                caption: L("Xoá ứng dụng, cài đặt, cache, log và dữ liệu cục bộ"),
                button: L("Gỡ cài đặt…"),
                isDestructive: true,
                isBusy: isUninstalling,
                action: { isConfirmingUninstall = true }
            )
            .alert(L("Gỡ cài đặt PHTV?"), isPresented: $isConfirmingUninstall) {
                Button(L("Hủy"), role: .cancel) {}
                Button(L("Gỡ cài đặt"), role: .destructive, action: uninstall)
            } message: {
                Text(L("PHTV sẽ tắt, xoá ứng dụng cùng toàn bộ cài đặt, dữ liệu cục bộ, cache, log và dữ liệu tạm liên quan. Hành động này không thể hoàn tác."))
            }
        }
        .alert(L("Lỗi"), isPresented: Binding(get: { uninstallError != nil }, set: { if !$0 { uninstallError = nil } })) {
            Button("OK") {}
        } message: {
            Text(uninstallError ?? "")
        }
    }

    private func uninstall() {
        guard !isUninstalling else { return }
        isUninstalling = true
        do {
            try PHTVUninstaller.scheduleCleanUninstall()
        } catch {
            isUninstalling = false
            uninstallError = error.localizedDescription
        }
    }
}

#Preview {
    GeneralSettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 700)
}
