//
//  SettingsPage.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// A page of Settings: one column of cards. The setting chosen in the search
/// is brought into view and marked for a moment.
struct SettingsPage<Content: View>: View {
    @Environment(\.settingsSearchTarget) private var searchTarget
    @State private var names: [String] = []
    @ViewBuilder let content: Content

    private var markedName: String? { searchTarget?.name(on: names) }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: SettingsLayout.sectionSpacing) {
                    content
                }
                .environment(\.settingsMarkedName, markedName)
                .frame(maxWidth: SettingsLayout.contentMaxWidth)
                .frame(maxWidth: .infinity)
                .padding(SettingsLayout.contentPadding)
            }
            .settingsBackground()
            .onPreferenceChange(SettingsNamesKey.self) { names = $0 }
            .onChange(of: markedName) { _, name in
                guard let name else { return }
                withAnimation { proxy.scrollTo(name, anchor: .center) }
            }
        }
    }
}

// MARK: - Search

/// The setting to show after a search, by the name on its page.
struct SettingsSearchTarget: Equatable {
    /// How long the setting stays marked.
    static let duration: Duration = .seconds(2)

    let name: String
    /// What to mark while the setting itself is hidden.
    let parent: String?
    private let id = UUID()

    init(name: String, parent: String? = nil) {
        self.name = name
        self.parent = parent
    }

    init(_ item: SettingsItem) {
        self.init(name: L(key: item.title), parent: item.parent.map { L(key: $0) })
    }

    func name(on page: [String]) -> String? {
        [name, parent].compactMap(\.self).first(where: page.contains)
    }
}

/// The names of the settings a page shows now.
struct SettingsNamesKey: PreferenceKey {
    static let defaultValue: [String] = []
    static func reduce(value: inout [String], nextValue: () -> [String]) { value += nextValue() }
}

private struct SettingsSearchTargetKey: EnvironmentKey {
    static let defaultValue: SettingsSearchTarget? = nil
}

private struct SettingsMarkedNameKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    var settingsSearchTarget: SettingsSearchTarget? {
        get { self[SettingsSearchTargetKey.self] }
        set { self[SettingsSearchTargetKey.self] = newValue }
    }

    fileprivate var settingsMarkedName: String? {
        get { self[SettingsMarkedNameKey.self] }
        set { self[SettingsMarkedNameKey.self] = newValue }
    }
}

private struct SettingsNameModifier: ViewModifier {
    @Environment(\.settingsMarkedName) private var markedName
    let name: String

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.accentColor.opacity(markedName == name ? 0.18 : 0))
                    .padding(.horizontal, -8)
                    .animation(.easeInOut(duration: 0.3), value: markedName)
            }
            .id(name)
            .preference(key: SettingsNamesKey.self, value: [name])
    }
}

extension View {
    /// Lets the search find this row or card by the name it shows.
    func settingsName(_ name: String) -> some View {
        modifier(SettingsNameModifier(name: name))
    }
}
