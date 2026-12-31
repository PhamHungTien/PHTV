//
//  AppsSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Observation
import SwiftUI

/// What differs from one app to the next.
struct AppsSettingsView: View {
    @Environment(AppState.self) private var appState
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsPage {
            memoryCard
            englishCard
            stepByStepCard
        }
    }

    private var memoryCard: some View {
        SettingsCard(L("Ghi nhớ theo ứng dụng")) {
            SettingsToggleRow(
                title: L("Nhớ chế độ Việt/Anh"),
                caption: L("Quay lại ứng dụng nào thì dùng lại chế độ đã gõ ở đó"),
                isOn: bindable.useSmartSwitchKey
            )
            SettingsDivider()
            SettingsToggleRow(title: L("Nhớ bảng mã"), isOn: bindable.rememberCode)
        }
    }

    private var englishCard: some View {
        SettingsCard(
            L("Tiếng Anh theo ứng dụng"),
            caption: appState.excludedApps.isEmpty
                ? nil : L("“Tự chuyển” vẫn bật lại tiếng Việt được, “Khóa tiếng Anh” thì không"),
            accessory: { AddAppMenu(onAdd: appState.addExcludedApp) }
        ) {
            AppList(
                apps: appState.excludedApps,
                emptyText: L("Thêm ứng dụng bạn chỉ gõ tiếng Anh, như Terminal hay Xcode"),
                onRemove: appState.removeExcludedApp
            ) { app in
                AppRulePicker(
                    name: L("Cách dùng tiếng Anh trong \(app.name)"),
                    title: \EnglishAppBehavior.displayName,
                    selection: Binding(
                        get: { app.englishBehavior },
                        set: { appState.updateExcludedApp(app, behavior: $0) }
                    )
                )
                .help(app.englishBehavior.helpText)
            }
        }
    }

    private var stepByStepCard: some View {
        SettingsCard(
            L("Gửi từng phím"),
            caption: L("Dùng khi ứng dụng bị mất chữ hoặc lặp chữ lúc gõ"),
            accessory: { AddAppMenu(onAdd: appState.addSendKeyStepByStepApp) }
        ) {
            SettingsToggleRow(title: L("Bật cho mọi ứng dụng"), isOn: bindable.sendKeyStepByStep)
            // On for every app there is none left to add.
            if !appState.sendKeyStepByStep || !appState.sendKeyStepByStepApps.isEmpty {
                SettingsDivider()
                AppList(
                    apps: appState.sendKeyStepByStepApps,
                    emptyText: L("Hoặc thêm từng ứng dụng cần chế độ này"),
                    onRemove: appState.removeSendKeyStepByStepApp
                )
            }
        }
    }
}

#Preview {
    AppsSettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 680)
}
