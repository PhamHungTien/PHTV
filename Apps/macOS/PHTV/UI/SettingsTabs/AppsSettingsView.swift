//
//  AppsSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Observation
import SwiftUI
import UniformTypeIdentifiers

struct AppsSettingsView: View {
    var body: some View {
        ScrollView {
            LazyVStack(spacing: SettingsLayout.sectionSpacing) {
                PerAppMemorySettingsCard()
                EnglishAppRulesSettingsCard()
                StepByStepSettingsCard()
                AdvancedCompatibilitySettingsCard()

                Spacer(minLength: SettingsLayout.sectionSpacing)
            }
            .settingsPageFrame()
        }
        .settingsBackground()
    }
}

// MARK: - Remember per-app state

private struct PerAppMemorySettingsCard: View {
    @Environment(AppState.self) private var appState
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsCard(
            title: L("Ghi nhớ theo ứng dụng"),
            subtitle: L("Khôi phục chế độ gõ và bảng mã đã dùng gần nhất"),
            icon: "brain.fill",
            displaysSubtitle: false
        ) {
            VStack(spacing: 0) {
                SettingsToggleRow(
                    icon: "arrow.left.arrow.right",
                    iconColor: .accentColor,
                    title: L("Chế độ Việt/Anh"),
                    subtitle: L("Khôi phục chế độ gõ gần nhất của từng ứng dụng"),
                    isOn: bindable.useSmartSwitchKey
                )

                SettingsDivider()

                SettingsToggleRow(
                    icon: "memorychip.fill",
                    iconColor: .accentColor,
                    title: L("Bảng mã"),
                    subtitle: L("Lưu bảng mã riêng cho từng ứng dụng"),
                    isOn: bindable.rememberCode
                )
            }
        }
    }
}

// MARK: - English rules

private struct EnglishAppRulesSettingsCard: View {
    @Environment(AppState.self) private var appState
    @State private var pickerDestination: AppSelectionPickerDestination?

    var body: some View {
        SettingsCard(
            title: L("Tiếng Anh theo ứng dụng"),
            subtitle: L("Tự chuyển hoặc khóa tiếng Anh riêng cho từng ứng dụng"),
            icon: "e.circle.fill",
            displaysSubtitle: false,
            trailing: {
                AppSelectionAddMenu {
                    pickerDestination = $0
                }
            }
        ) {
            AlwaysEnglishAppsView()
        }
        .fileImporter(
            isPresented: presentationBinding(for: .applicationsFolder),
            allowedContentTypes: [.application],
            allowsMultipleSelection: true,
            onCompletion: addEnglishApps(from:)
        )
        .sheet(isPresented: presentationBinding(for: .runningApps)) {
            RunningAppsPickerView { apps in
                apps.forEach(appState.addExcludedApp)
            }
        }
        .sheet(isPresented: presentationBinding(for: .bundleIdentifier)) {
            ManualBundleIdInputView { bundleIdentifier in
                let metadata = AppSelectionResolver.metadata(for: bundleIdentifier)
                appState.addExcludedApp(
                    ExcludedApp(
                        bundleIdentifier: bundleIdentifier,
                        name: metadata.name,
                        path: metadata.path
                    )
                )
            }
        }
    }

    private func addEnglishApps(from result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }
        urls.compactMap(ExcludedApp.init(from:)).forEach(appState.addExcludedApp)
    }

    private func presentationBinding(
        for destination: AppSelectionPickerDestination
    ) -> Binding<Bool> {
        Binding(
            get: { pickerDestination == destination },
            set: { isPresented in
                if isPresented {
                    pickerDestination = destination
                } else if pickerDestination == destination {
                    pickerDestination = nil
                }
            }
        )
    }
}

// MARK: - Step-by-step compatibility

private struct StepByStepSettingsCard: View {
    @Environment(AppState.self) private var appState
    @State private var pickerDestination: AppSelectionPickerDestination?
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsCard(
            title: L("Gửi từng phím"),
            subtitle: L("Bật cho mọi ứng dụng hoặc tự động bật ở ứng dụng đã chọn"),
            icon: "keyboard.badge.ellipsis",
            displaysSubtitle: false,
            trailing: {
                AppSelectionAddMenu {
                    pickerDestination = $0
                }
            }
        ) {
            VStack(spacing: 0) {
                SettingsToggleRow(
                    icon: "keyboard.badge.ellipsis",
                    iconColor: .accentColor,
                    title: L("Bật cho mọi ứng dụng"),
                    subtitle: L("Gửi từng ký tự một để tăng độ ổn định"),
                    isOn: bindable.sendKeyStepByStep
                )

                SettingsDivider()

                SendKeyStepByStepAppsView()
            }
        }
        .fileImporter(
            isPresented: presentationBinding(for: .applicationsFolder),
            allowedContentTypes: [.application],
            allowsMultipleSelection: true,
            onCompletion: addStepByStepApps(from:)
        )
        .sheet(isPresented: presentationBinding(for: .runningApps)) {
            AppSelectionRunningAppsPickerView<SendKeyStepByStepApp> { apps in
                apps.forEach(appState.addSendKeyStepByStepApp)
            }
        }
        .sheet(isPresented: presentationBinding(for: .bundleIdentifier)) {
            ManualBundleIdInputView { bundleIdentifier in
                let metadata = AppSelectionResolver.metadata(for: bundleIdentifier)
                appState.addSendKeyStepByStepApp(
                    SendKeyStepByStepApp(
                        bundleIdentifier: bundleIdentifier,
                        name: metadata.name,
                        path: metadata.path
                    )
                )
            }
        }
    }

    private func addStepByStepApps(from result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }
        urls.compactMap(SendKeyStepByStepApp.init(from:))
            .forEach(appState.addSendKeyStepByStepApp)
    }

    private func presentationBinding(
        for destination: AppSelectionPickerDestination
    ) -> Binding<Bool> {
        Binding(
            get: { pickerDestination == destination },
            set: { isPresented in
                if isPresented {
                    pickerDestination = destination
                } else if pickerDestination == destination {
                    pickerDestination = nil
                }
            }
        )
    }
}

// MARK: - Advanced compatibility

private struct AdvancedCompatibilitySettingsCard: View {
    @Environment(AppState.self) private var appState
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        SettingsCard(
            title: L("Tương thích nâng cao"),
            subtitle: L("Hỗ trợ các bố cục bàn phím đặc biệt"),
            icon: "puzzlepiece.extension.fill",
            displaysSubtitle: false
        ) {
            VStack(spacing: 0) {
                SettingsToggleRow(
                    icon: "keyboard.fill",
                    iconColor: .accentColor,
                    title: L("Bố cục bàn phím đặc biệt"),
                    subtitle: L("Hỗ trợ Dvorak, Colemak và các bố cục đặc biệt"),
                    isOn: bindable.performLayoutCompat
                )
            }
        }
    }
}

enum AppSelectionResolver {
    static func metadata(for bundleIdentifier: String) -> (name: String, path: String) {
        if let runningApp = NSWorkspace.shared.runningApplications.first(where: {
            $0.bundleIdentifier == bundleIdentifier
        }), let name = runningApp.localizedName {
            return (name, runningApp.bundleURL?.path ?? "")
        }

        if let appURL = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: bundleIdentifier
        ) {
            let bundle = Bundle(url: appURL)
            let name = bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                ?? bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String
                ?? appURL.deletingPathExtension().lastPathComponent
            return (name, appURL.path)
        }

        return (
            bundleIdentifier.components(separatedBy: ".").last ?? bundleIdentifier,
            ""
        )
    }
}

#Preview {
    AppsSettingsView()
        .environment(AppState.shared)
        .frame(width: 620, height: 680)
}
