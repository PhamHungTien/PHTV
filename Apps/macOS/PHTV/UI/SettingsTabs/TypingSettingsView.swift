//
//  TypingSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI
import AudioToolbox
import Observation

struct TypingSettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var showingUpperCaseFilePicker = false
    @State private var showingUpperCaseRunningApps = false
    private var bindable: Bindable<AppState> { Bindable(appState) }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: SettingsLayout.sectionSpacing) {
                // Status Card (only show when permission is missing)
                if !appState.isTypingPermissionReady {
                    StatusCard(runtimeHealth: appState.typingRuntimeHealth)
                }

                // Input Configuration
                SettingsCard(
                    title: L("Thiết lập bộ gõ"),
                    subtitle: L("Chọn phương pháp gõ và bảng mã phù hợp"),
                    icon: "keyboard.fill"
                ) {
                    VStack(spacing: 0) {
                        SettingsPickerRow(
                            title: L("Phương pháp gõ"),
                            selection: bindable.inputMethod,
                            selectedTitle: appState.inputMethod.displayName
                        ) {
                            ForEach(InputMethod.allCases) { method in
                                Text(method.displayName).tag(method)
                            }
                        }

                        SettingsDivider()

                        SettingsPickerRow(
                            title: L("Bảng mã"),
                            selection: bindable.codeTable,
                            selectedTitle: appState.codeTable.displayName
                        ) {
                            ForEach(CodeTable.allCases) { table in
                                Text(table.displayName).tag(table)
                            }
                        }
                    }
                }

                // Enhancement Features
                SettingsCard(
                    title: L("Tối ưu gõ"),
                    subtitle: L("Tăng tốc và cải thiện trải nghiệm"),
                    icon: "wand.and.stars"
                ) {
                    VStack(spacing: 0) {
                        SettingsToggleRow(
                            icon: "textformat.abc.dottedunderline",
                            iconColor: .accentColor,
                            title: L("Kiểm tra chính tả"),
                            subtitle: L("Tự động sửa lỗi khi gõ sai cấu trúc tiếng Việt"),
                            isOn: bindable.checkSpelling
                        )

                        SettingsDivider()

                        SettingsToggleRow(
                            icon: "a.circle.fill",
                            iconColor: .accentColor,
                            title: L("Chính tả mới (oà, uý)"),
                            subtitle: L("Ưu tiên dấu trên chữ (oà, uý) thay vì òa, úy"),
                            isOn: bindable.useModernOrthography
                        )

                        SettingsDivider()

                        SettingsToggleRow(
                            icon: "textformat.abc",
                            iconColor: .accentColor,
                            title: L("Viết hoa đầu câu"),
                            subtitle: L("Tự động viết hoa sau dấu kết thúc câu"),
                            isOn: bindable.upperCaseFirstChar
                        )

                        // Upper Case Excluded Apps (only show when feature is enabled)
                        if appState.upperCaseFirstChar {
                            SettingsDivider()

                            UpperCaseExcludedAppsSection(
                                showingFilePicker: $showingUpperCaseFilePicker,
                                showingRunningApps: $showingUpperCaseRunningApps
                            )
                        }

                        SettingsDivider()

                        SettingsToggleRow(
                            icon: "circle.fill",
                            iconColor: .accentColor,
                            title: L("Thêm dấu chấm khi gõ 2 lần phím cách"),
                            subtitle: L("Tự thay hai phím cách bằng dấu chấm (thiết lập hệ thống macOS)"),
                            isOn: bindable.doubleSpacePeriodEnabled
                        )

                        SettingsDivider()

                        SettingsRowLayout {
                            Text(L("Tự động khôi phục từ"))
                                .font(.body)
                                .layoutPriority(1)

                            HStack(spacing: 8) {
                                Picker(L("Chế độ khôi phục"), selection: bindable.autoRestoreEnglishWordMode) {
                                    ForEach(AutoRestoreEnglishMode.allCases) { mode in
                                        Text(mode.controlTitle).tag(mode)
                                    }
                                }
                                .labelsHidden()
                                .controlSize(.small)
                                .disabled(!appState.autoRestoreEnglishWord)

                                Toggle(L("Tự động khôi phục từ"), isOn: bindable.autoRestoreEnglishWord)
                                    .labelsHidden()
                                    .toggleStyle(.switch)
                                    .controlSize(.small)
                                    .fixedSize()
                                    .frame(width: SettingsLayout.toggleControlWidth, alignment: .trailing)
                            }
                        }
                        .padding(.vertical, SettingsLayout.rowVerticalPadding)

                        SettingsDivider()

                        SettingsToggleRow(
                            icon: "hare.fill",
                            iconColor: .accentColor,
                            title: L("Gõ nhanh Telex"),
                            subtitle: L("Tăng tốc: cc→ch, gg→gi, kk→kh, nn→ng…"),
                            isOn: bindable.quickTelex
                        )
                    }
                }

                // Advanced Consonants
                SettingsCard(
                    title: L("Phụ âm nhanh"),
                    subtitle: L("Gõ tắt phụ âm đầu và cuối"),
                    icon: "character.textbox"
                ) {
                    VStack(spacing: 0) {
                        SettingsToggleRow(
                            icon: "character.cursor.ibeam",
                            iconColor: .accentColor,
                            title: L("Phụ âm tùy chỉnh"),
                            subtitle: L("Bổ sung phụ âm đầu gồm một hoặc hai chữ cái"),
                            isOn: bindable.allowConsonantZFWJ
                        )
                        PHTVCustomConsonantsEditor(entries: bindable.customConsonants)
                            .disabled(!appState.allowConsonantZFWJ)
                            .opacity(appState.allowConsonantZFWJ ? 1 : 0.55)


                        SettingsDivider()

                        SettingsToggleRow(
                            icon: "arrow.right.circle.fill",
                            iconColor: .accentColor,
                            title: L("Phụ âm đầu nhanh"),
                            subtitle: L("Gõ tắt: f→ph, j→gi, w→qu…"),
                            isOn: bindable.quickStartConsonant
                        )

                        SettingsDivider()

                        SettingsToggleRow(
                            icon: "arrow.left.circle.fill",
                            iconColor: .accentColor,
                            title: L("Phụ âm cuối nhanh"),
                            subtitle: L("Gõ tắt: g→ng, h→nh, k→ch…"),
                            isOn: bindable.quickEndConsonant
                        )
                    }
                }

                Spacer(minLength: SettingsLayout.sectionSpacing)
            }
            .settingsPageFrame()
        }
        .settingsBackground()
    }
}

// Components moved to SettingsComponents.swift


// MARK: - Upper Case Excluded Apps Section

struct UpperCaseExcludedAppsSection: View {
    @Environment(AppState.self) private var appState
    @Binding var showingFilePicker: Bool
    @Binding var showingRunningApps: Bool
    @State private var showingBundleIdInput = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header with add button
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Ứng dụng không viết hoa"))
                        .font(.headline)
                    Text(L("Tắt viết hoa đầu câu trong các ứng dụng này — chọn áp dụng cho cả hai ngôn ngữ hoặc chỉ tiếng Anh / chỉ tiếng Việt"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Menu {
                    Button(action: { showingRunningApps = true }) {
                        Label(L("Chọn từ ứng dụng đang chạy"), systemImage: "apps.iphone")
                    }

                    Button(action: { showingFilePicker = true }) {
                        Label(L("Chọn từ thư mục Applications"), systemImage: "folder")
                    }

                    Divider()

                    Button(action: { showingBundleIdInput = true }) {
                        Label(L("Nhập Bundle ID thủ công"), systemImage: "keyboard")
                    }
                } label: {
                    Label(L("Thêm"), systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .medium))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            // Apps List
            if appState.upperCaseExcludedApps.isEmpty {
                UpperCaseEmptyAppsView(
                    onPickRunningApps: { showingRunningApps = true },
                    onPickFromApplications: { showingFilePicker = true }
                )
            } else {
                UpperCaseExcludedAppsList(
                    apps: appState.upperCaseExcludedApps,
                    onRemove: { app in
                        appState.removeUpperCaseExcludedApp(app)
                    },
                    onChangeScope: { app, scope in
                        appState.updateUpperCaseExcludedApp(app, scope: scope)
                    }
                )
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .fileImporter(
            isPresented: $showingFilePicker,
            allowedContentTypes: [.application],
            allowsMultipleSelection: true
        ) { result in
            handleFilePickerResult(result)
        }
        .sheet(isPresented: $showingRunningApps) {
            UpperCaseRunningAppsPickerView { apps in
                for app in apps {
                    appState.addUpperCaseExcludedApp(app)
                }
            }
        }
        .sheet(isPresented: $showingBundleIdInput) {
            ManualBundleIdInputView { bundleId in
                let name = resolveAppName(for: bundleId)
                let app = ExcludedApp(bundleIdentifier: bundleId, name: name, path: "")
                appState.addUpperCaseExcludedApp(app)
            }
        }
    }

    private func resolveAppName(for bundleId: String) -> String {
        if let runningApp = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleId }),
           let name = runningApp.localizedName {
            return name
        }
        return bundleId.components(separatedBy: ".").last ?? bundleId
    }

    private func handleFilePickerResult(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }

        for url in urls {
            if let app = ExcludedApp(from: url) {
                appState.addUpperCaseExcludedApp(app)
            }
        }
    }
}

// MARK: - Upper Case Empty Apps View

private struct UpperCaseEmptyAppsView: View {
    let onPickRunningApps: () -> Void
    let onPickFromApplications: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "app.badge.checkmark")
                .font(.system(size: 24))
                .foregroundStyle(.tertiary)

            VStack(alignment: .leading, spacing: 2) {
                Text(L("Chưa có ứng dụng nào"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    Button(L("Đang chạy")) {
                        onPickRunningApps()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.accentColor)

                    Text("•")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)

                    Button("Applications") {
                        onPickFromApplications()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.accentColor)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

// MARK: - Upper Case Excluded Apps List

private struct UpperCaseExcludedAppsList: View {
    let apps: [ExcludedApp]
    let onRemove: (ExcludedApp) -> Void
    let onChangeScope: (ExcludedApp, UpperCaseExcludeScope) -> Void

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(apps) { app in
                UpperCaseExcludedAppRow(
                    app: app,
                    onChangeScope: { onChangeScope(app, $0) },
                    onRemove: { onRemove(app) }
                )

                if app.id != apps.last?.id {
                    Divider()
                        .padding(.leading, 52)
                }
            }
        }
    }
}

// MARK: - Upper Case Excluded App Row

private struct UpperCaseExcludedAppRow: View {
    let app: ExcludedApp
    let onChangeScope: (UpperCaseExcludeScope) -> Void
    let onRemove: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            // App Icon
            if let icon = AppIconCache.shared.icon(for: app.path, size: 32) {
                Image(nsImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 32, height: 32)
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
            }

            // App Info
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)

                Text(app.bundleIdentifier)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            // Which typing language the exclusion applies to
            Picker(
                "",
                selection: Binding(
                    get: { app.upperCaseScope },
                    set: { onChangeScope($0) }
                )
            ) {
                ForEach(UpperCaseExcludeScope.allCases) { scope in
                    Text(scope.displayName).tag(scope)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
            .help(L("Chọn khi nào tắt viết hoa đầu câu trong ứng dụng này"))

            // Remove Button
            Button(action: onRemove) {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(.red)
                    .imageScale(.medium)
            }
            .buttonStyle(.plain)
            .opacity(isHovered ? 1 : 0.5)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isHovered ? Color.primary.opacity(0.05) : Color.clear)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Upper Case Running Apps Picker

struct UpperCaseRunningAppsPickerView: View {
    @Environment(\.dismiss) private var dismiss
    let onSelect: ([ExcludedApp]) -> Void

    @State private var runningApps: [ExcludedApp] = []
    @State private var selectedApps: Set<String> = []
    @State private var searchText = ""

    var filteredApps: [ExcludedApp] {
        if searchText.isEmpty {
            return runningApps
        }
        return runningApps.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.bundleIdentifier.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(L("Chọn ứng dụng"))
                    .font(.headline)

                Spacer()

                Button(L("Huỷ")) {
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            .padding()

            // Search
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(L("Tìm kiếm..."), text: $searchText)
                    .settingsTextField()
                    .textFieldStyle(.roundedBorder)
            }
            .padding(.horizontal)

            // Apps List
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filteredApps) { app in
                        UpperCaseRunningAppRow(
                            app: app,
                            isSelected: selectedApps.contains(app.bundleIdentifier)
                        ) {
                            if selectedApps.contains(app.bundleIdentifier) {
                                selectedApps.remove(app.bundleIdentifier)
                            } else {
                                selectedApps.insert(app.bundleIdentifier)
                            }
                        }

                        if app.id != filteredApps.last?.id {
                            Divider()
                                .padding(.leading, 52)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            .frame(maxHeight: 300)

            Divider()

            // Footer
            HStack {
                Text(L("%@ ứng dụng được chọn", "\(selectedApps.count)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button(L("Thêm")) {
                    let appsToAdd = runningApps.filter { selectedApps.contains($0.bundleIdentifier) }
                    onSelect(appsToAdd)
                    dismiss()
                }
                .adaptiveProminentButtonStyle()
                .disabled(selectedApps.isEmpty)
            }
            .padding()
        }
        .frame(width: 400, height: 500)
        .task {
            loadRunningApps()
        }
        .onDisappear {
            runningApps = []
            selectedApps = []
            searchText = ""
        }
    }

    private func loadRunningApps() {
        let workspace = NSWorkspace.shared
        let apps = workspace.runningApplications
            .filter { $0.activationPolicy != .prohibited }
            .compactMap { app -> ExcludedApp? in
                guard let bundleId = app.bundleIdentifier,
                      let name = app.localizedName,
                      let url = app.bundleURL
                else { return nil }
                return ExcludedApp(bundleIdentifier: bundleId, name: name, path: url.path)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        // Remove duplicates
        var seen = Set<String>()
        runningApps = apps.filter { seen.insert($0.bundleIdentifier).inserted }
    }
}

// MARK: - Upper Case Running App Row

private struct UpperCaseRunningAppRow: View {
    let app: ExcludedApp
    let isSelected: Bool
    let onToggle: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                // Checkbox
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .imageScale(.large)

                // App Icon
                if let icon = AppIconCache.shared.icon(for: app.path, size: 28) {
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                } else {
                    Image(systemName: "app.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                }

                // App Info
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(app.bundleIdentifier)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(isHovered ? Color.primary.opacity(0.05) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

#Preview {
    TypingSettingsView()
        .environment(AppState.shared)
        .frame(width: 500, height: 800)
}
