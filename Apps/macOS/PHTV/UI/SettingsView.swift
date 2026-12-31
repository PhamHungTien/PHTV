//
//  SettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

// MARK: - Main Settings View
struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedTab: SettingsTab = .typing
    @State private var searchText = ""
    @State private var searchTarget: SettingsSearchTarget?

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        splitView
            .onChange(of: appState.requestedSettingsTab, initial: true) { _, tab in
                guard let tab else { return }
                selectedTab = tab
                appState.requestedSettingsTab = nil
            }
            .onChange(of: appState.showIconOnDock) { _, isShown in
                AppDelegate.current()?.showIcon(isShown)
            }
            .task(id: searchTarget) {
                guard searchTarget != nil,
                      (try? await Task.sleep(for: SettingsSearchTarget.duration)) != nil else { return }
                searchTarget = nil
            }
    }

    private var splitView: some View {
        // Read here so the window title below follows the interface language.
        let _ = PHTVLanguageModel.shared.language
        return NavigationSplitView {
            sidebar
        } detail: {
            SettingsTabPage(tab: selectedTab)
                .phtvLanguageScoped()
                .environment(appState)
                .environment(\.settingsSearchTarget, searchTarget)
                // Tab selection replaces content immediately; the system owns sidebar animation.
                .animation(nil, value: selectedTab)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle(selectedTab.title)
        .conditionalSearchable(text: $searchText, prompt: L("Tìm nhanh cài đặt…"))
        .settingsSearchToolbarBehavior()
        // Let the split view resize its columns inside the freely resizable window.
        .navigationSplitViewStyle(.balanced)
    }

    private var sidebar: some View {
        List(selection: $selectedTab) {
            if isSearching {
                searchResults
            } else {
                ForEach(SettingsTabSection.allCases) { section in
                    Section {
                        ForEach(section.tabs) { tab in
                            SettingsSidebarRow(tab: tab)
                                .tag(tab)
                        }
                    } header: {
                        SettingsSidebarHeader(section: section)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(
            min: SettingsLayout.sidebarMinWidth,
            ideal: SettingsLayout.sidebarIdealWidth,
            max: SettingsLayout.sidebarMaxWidth
        )
        .animation(nil, value: selectedTab)
    }

    @ViewBuilder
    private var searchResults: some View {
        let results = SettingsItem.search(searchText)
        if results.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.title)
                    .foregroundStyle(.tertiary)
                Text(L("Không có kết quả cho \"\(searchText)\""))
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text(L("Hãy thử từ khóa khác"))
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
            }
            // A sidebar cuts a text to one line unless it is told not to.
            .lineLimit(4)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding()
        } else {
            ForEach(results) { item in
                SearchResultRow(item: item) {
                    selectedTab = item.tab
                    searchTarget = SettingsSearchTarget(item)
                    searchText = ""
                }
            }
        }
    }
}

/// Only the page on show exists.
struct SettingsTabPage: View {
    let tab: SettingsTab

    var body: some View {
        switch tab {
        case .typing: TypingSettingsView()
        case .macro: MacroSettingsView()
        case .apps: AppsSettingsView()
        case .hotkeys: HotkeySettingsView()
        case .phtvPicker: PHTVPickerSettingsView()
        case .clipboardHistory: ClipboardHistorySettingsView()
        case .convertTool: ConvertToolView()
        case .keyboardCleaning: KeyboardCleaningSettingsView()
        case .general: GeneralSettingsView()
        case .bugReport: BugReportView()
        case .about: AboutView()
        }
    }
}

// MARK: - Sidebar Row

// A new language does not build the list anew, because the row selected then
// would stay bold for good. Every part of it reads the language itself.

struct SettingsSidebarHeader: View {
    let section: SettingsTabSection

    var body: some View {
        let _ = PHTVLanguageModel.shared.language
        Text(section.title)
    }
}

struct SettingsSidebarRow: View {
    let tab: SettingsTab

    var body: some View {
        let _ = PHTVLanguageModel.shared.language
        Label {
            Text(tab.title)
                .font(.body)
        } icon: {
            Image(systemName: tab.iconName)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Search Result Row

struct SearchResultRow: View {
    let item: SettingsItem
    let action: () -> Void

    var body: some View {
        let _ = PHTVLanguageModel.shared.language
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: item.tab.iconName)
                    .font(.system(size: 15, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
                    .frame(width: 20)

                VStack(alignment: .leading, spacing: 2) {
                    Text(L(key: item.title))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(item.tab.title)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SettingsView()
        .environment(AppState.shared)
}
