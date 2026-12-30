//
//  AppListComponents.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import SwiftUI

// MARK: - List

/// The apps a rule applies to. `detail` holds what can be chosen for each app.
struct AppList<App: AppSelectionEntry, Detail: View>: View {
    let apps: [App]
    /// What to say while the list is empty: which apps belong here.
    var emptyText: String?
    let onRemove: (App) -> Void
    @ViewBuilder let detail: (App) -> Detail
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if apps.isEmpty, let emptyText {
                Text(emptyText)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, SettingsLayout.rowVerticalPadding)
            }
            ForEach(apps) { app in
                AppListRow(app: app, onRemove: { onRemove(app) }, detail: detail(app))
                if app.id != apps.last?.id {
                    SettingsDivider()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: apps)
    }
}

extension AppList where Detail == EmptyView {
    init(apps: [App], emptyText: String? = nil, onRemove: @escaping (App) -> Void) {
        self.init(apps: apps, emptyText: emptyText, onRemove: onRemove, detail: { _ in EmptyView() })
    }
}

private struct AppListRow<App: AppSelectionEntry, Detail: View>: View {
    let app: App
    let onRemove: () -> Void
    let detail: Detail
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            AppSelectionIconView(path: app.path, size: 24)
                .frame(width: 24, height: 24)
            Text(app.name)
                .lineLimit(1)
                .help(app.bundleIdentifier)
            Spacer(minLength: 12)
            detail
            Button(action: onRemove) {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(isHovered ? Color.red : .secondary)
            }
            .buttonStyle(.plain)
            .opacity(isHovered ? 1 : 0.65)
            .help(L("Xóa \(app.name) khỏi danh sách"))
            .accessibilityLabel(L("Xóa \(app.name)"))
        }
        .padding(.vertical, 6)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .contextMenu {
            Button(L("Xóa khỏi danh sách"), role: .destructive, action: onRemove)
        }
    }
}

/// What a rule does in one app, as a small menu at the end of its row.
struct AppRulePicker<Rule: Hashable & CaseIterable & Identifiable>: View where Rule.AllCases: RandomAccessCollection {
    let name: String
    let title: (Rule) -> String
    @Binding var selection: Rule

    var body: some View {
        Picker(name, selection: $selection) {
            ForEach(Rule.allCases) { rule in
                Text(title(rule)).tag(rule)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .buttonStyle(.borderless)
        .controlSize(.small)
        .fixedSize()
    }
}

struct AppSelectionIconView: View {
    let path: String
    var size: CGFloat = 32

    var body: some View {
        if let icon = AppIconCache.shared.icon(for: path, size: size) {
            Image(nsImage: icon)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "app.fill")
                .font(.system(size: size * 0.75))
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Adding apps

/// "Thêm": a running app, one from the Applications folder, or a bundle ID.
struct AddAppMenu<App: AppSelectionEntry>: View {
    let onAdd: (App) -> Void
    @State private var isChoosingFile = false
    @State private var sheet: Sheet?

    private enum Sheet: Identifiable {
        case runningApps, bundleIdentifier
        var id: Self { self }
    }

    var body: some View {
        Menu {
            Button { sheet = .runningApps } label: {
                Label(L("Ứng dụng đang chạy"), systemImage: "macwindow")
            }
            Button { isChoosingFile = true } label: {
                Label(L("Chọn trong Ứng dụng…"), systemImage: "folder")
            }
            Divider()
            Button { sheet = .bundleIdentifier } label: {
                Label(L("Nhập Bundle ID…"), systemImage: "number")
            }
        } label: {
            Label(L("Thêm"), systemImage: "plus")
        }
        .menuStyle(.button)
        .buttonStyle(.bordered)
        .controlSize(.small)
        .fixedSize()
        .accessibilityLabel(L("Thêm ứng dụng"))
        .fileImporter(
            isPresented: $isChoosingFile,
            allowedContentTypes: [.application],
            allowsMultipleSelection: true
        ) { result in
            guard case .success(let urls) = result else { return }
            urls.compactMap(App.init(from:)).forEach(onAdd)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .runningApps:
                RunningAppsPickerView<App> { $0.forEach(onAdd) }
            case .bundleIdentifier:
                ManualBundleIdInputView { bundleIdentifier in
                    let app = AppSelectionResolver.metadata(for: bundleIdentifier)
                    onAdd(App(bundleIdentifier: bundleIdentifier, name: app.name, path: app.path))
                }
            }
        }
    }
}

enum AppSelectionResolver {
    /// The name and place of an app that is running or installed.
    static func metadata(for bundleIdentifier: String) -> (name: String, path: String) {
        if let running = NSWorkspace.shared.runningApplications.first(where: {
            $0.bundleIdentifier == bundleIdentifier
        }), let name = running.localizedName {
            return (name, running.bundleURL?.path ?? "")
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            let bundle = Bundle(url: url)
            let name = bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                ?? bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String
                ?? url.deletingPathExtension().lastPathComponent
            return (name, url.path)
        }
        return (bundleIdentifier.components(separatedBy: ".").last ?? bundleIdentifier, "")
    }
}

struct RunningAppsPickerView<App: AppSelectionEntry>: View {
    let onSelect: ([App]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var runningApps: [App] = []
    @State private var selection: Set<String> = []
    @State private var searchText = ""

    private var filteredApps: [App] {
        guard !searchText.isEmpty else { return runningApps }
        return runningApps.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || $0.bundleIdentifier.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("Chọn ứng dụng"))
                    .font(.headline)
                Spacer()
                Button(L("Huỷ")) { dismiss() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            .padding()

            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(L("Tìm kiếm..."), text: $searchText)
                    .settingsTextField()
                    .textFieldStyle(.roundedBorder)
            }
            .padding(.horizontal)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filteredApps) { app in
                        RunningAppRow(app: app, isSelected: selection.contains(app.bundleIdentifier)) {
                            selection.formSymmetricDifference([app.bundleIdentifier])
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

            HStack {
                Text(L("\(selection.count) ứng dụng được chọn"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L("Thêm")) {
                    onSelect(runningApps.filter { selection.contains($0.bundleIdentifier) })
                    dismiss()
                }
                .adaptiveProminentButtonStyle()
                .disabled(selection.isEmpty)
            }
            .padding()
        }
        .frame(width: 400, height: 500)
        .task { runningApps = Self.loadRunningApps() }
    }

    private static func loadRunningApps() -> [App] {
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy != .prohibited }
            .compactMap { app in
                guard let identifier = app.bundleIdentifier, let name = app.localizedName, let url = app.bundleURL,
                      seen.insert(identifier).inserted else { return nil }
                return App(bundleIdentifier: identifier, name: name, path: url.path)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

private struct RunningAppRow<App: AppSelectionEntry>: View {
    let app: App
    let isSelected: Bool
    let onToggle: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .imageScale(.large)
                AppSelectionIconView(path: app.path, size: 28)
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .fontWeight(.medium)
                    Text(app.bundleIdentifier)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(isHovered ? Color.primary.opacity(0.05) : Color.clear)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct ManualBundleIdInputView: View {
    @Environment(\.dismiss) private var dismiss
    let onSubmit: (String) -> Void

    @State private var bundleId = ""

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text(L("Nhập Bundle ID"))
                    .font(.headline)

                Spacer()

                Button(L("Huỷ")) {
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            .padding()

            VStack(alignment: .leading, spacing: 8) {
                Text(L("Bundle ID của ứng dụng"))
                    .font(.subheadline)
                    .fontWeight(.medium)

                TextField("com.example.app", text: $bundleId)
                    .settingsTextField()
                    .textFieldStyle(.roundedBorder)

                Text(L("Mẹo: Mở Terminal và chạy lệnh sau để tìm Bundle ID:"))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(L("osascript -e 'id of app \"Tên App\"'"))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(6)
                    .textSelection(.enabled)
            }
            .padding(.horizontal)

            Spacer()

            Divider()

            HStack {
                Spacer()

                Button(L("Thêm")) {
                    let trimmed = bundleId.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        onSubmit(trimmed)
                        dismiss()
                    }
                }
                .adaptiveProminentButtonStyle()
                .disabled(bundleId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()
        }
        .frame(width: 400, height: 280)
    }
}
