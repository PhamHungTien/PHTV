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
            for url in urls {
                if let app = App(from: url) { onAdd(app) }
            }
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
    @State private var apps: [App] = []
    @State private var selection: Set<String> = []
    @State private var searchText = ""

    private var shownApps: [App] {
        guard !searchText.isEmpty else { return apps }
        return apps.filter {
            $0.name.localizedStandardContains(searchText) || $0.bundleIdentifier.localizedStandardContains(searchText)
        }
    }

    var body: some View {
        SettingsSheet(
            title: L("Ứng dụng đang chạy"),
            confirm: L("Thêm"),
            canConfirm: !selection.isEmpty,
            note: L("\(selection.count) ứng dụng được chọn"),
            onConfirm: {
                onSelect(apps.filter { selection.contains($0.bundleIdentifier) })
                dismiss()
            }
        ) {
            TextField(L("Tìm kiếm..."), text: $searchText)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(shownApps) { app in
                        RunningAppRow(app: app, isSelected: selection.contains(app.bundleIdentifier)) {
                            selection.formSymmetricDifference([app.bundleIdentifier])
                        }
                    }
                }
                .padding(4)
            }
            .frame(height: 300)
            .background(.primary.opacity(0.04), in: .rect(cornerRadius: 10))
        }
        .task { apps = Self.runningApps() }
    }

    /// The apps one types into, and those that live in the menu bar. The parts
    /// macOS and other apps run in the background are left out.
    private static func runningApps() -> [App] {
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .compactMap { app in
                guard let identifier = app.bundleIdentifier, let url = app.bundleURL,
                      let name = app.localizedName, !name.isEmpty,
                      isWorthListing(app, path: url.path), seen.insert(identifier).inserted else { return nil }
                return App(bundleIdentifier: identifier, name: name, path: url.path)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func isWorthListing(_ app: NSRunningApplication, path: String) -> Bool {
        switch app.activationPolicy {
        case .regular: true
        case .accessory:
            app.bundleIdentifier == "com.apple.Spotlight"
                || !["/System/", "/Library/Apple/"].contains(where: path.hasPrefix) && !path.contains(".app/")
        default: false
        }
    }
}

private struct RunningAppRow<App: AppSelectionEntry>: View {
    let app: App
    let isSelected: Bool
    let onToggle: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 10) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .imageScale(.large)
                AppSelectionIconView(path: app.path, size: 24)
                    .frame(width: 24, height: 24)
                Text(app.name)
                    .lineLimit(1)
                    .help(app.bundleIdentifier)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.primary.opacity(isHovered ? 0.06 : 0), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct ManualBundleIdInputView: View {
    let onSubmit: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var isFocused: Bool

    private var identifier: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var foundApp: (name: String, path: String)? {
        let app = AppSelectionResolver.metadata(for: identifier)
        return app.path.isEmpty ? nil : app
    }

    var body: some View {
        SettingsSheet(
            title: L("Thêm ứng dụng bằng Bundle ID"),
            confirm: L("Thêm"),
            canConfirm: !identifier.isEmpty,
            onConfirm: {
                onSubmit(identifier)
                dismiss()
            }
        ) {
            TextField("com.example.app", text: $text)
                .focused($isFocused)
                .accessibilityLabel("Bundle ID")
            Group {
                if identifier.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("Tìm Bundle ID bằng lệnh này trong Terminal:"))
                        Text(verbatim: "osascript -e 'id of app \"TextEdit\"'")
                            .monospaced()
                            .textSelection(.enabled)
                    }
                } else if let foundApp {
                    HStack(spacing: 8) {
                        AppSelectionIconView(path: foundApp.path, size: 20)
                            .frame(width: 20, height: 20)
                        Text(foundApp.name)
                    }
                } else {
                    Text(L("Không thấy ứng dụng này trên máy"))
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(minHeight: 34, alignment: .topLeading)
        }
        .onAppear { isFocused = true }
    }
}
