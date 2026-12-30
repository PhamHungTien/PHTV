//
//  MacroEditorView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// Adds a text shortcut or changes one.
struct MacroEditorView: View {
    /// nil adds a new one.
    let editingMacro: MacroItem?
    let categories: [MacroCategory]

    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @State private var shortcut: String
    @State private var content: String
    @State private var type: SnippetType
    @State private var category: UUID?
    /// The shortcuts there are besides this one.
    @State private var otherShortcuts: Set<String> = []
    @State private var hasFailed = false
    @FocusState private var isShortcutFocused: Bool

    init(editingMacro: MacroItem? = nil, categories: [MacroCategory] = [], defaultCategory: UUID? = nil) {
        self.editingMacro = editingMacro
        self.categories = categories
        _shortcut = State(initialValue: editingMacro?.shortcut ?? "")
        _content = State(initialValue: editingMacro?.expansion ?? "")
        _type = State(initialValue: editingMacro?.snippetType ?? .static)
        _category = State(initialValue: editingMacro?.categoryId ?? defaultCategory)
    }

    var body: some View {
        SettingsSheet(
            title: editingMacro == nil ? L("Thêm gõ tắt") : L("Sửa gõ tắt"),
            confirm: editingMacro == nil ? L("Thêm") : L("Lưu"),
            canConfirm: !name.isEmpty && problem == nil && (type == .clipboard || !text.isEmpty),
            onConfirm: save
        ) {
            VStack(alignment: .leading, spacing: 4) {
                SettingsField(L("Chữ viết tắt")) {
                    TextField("btw", text: $shortcut)
                        .focused($isShortcutFocused)
                }
                if let problem {
                    SettingsWarning(problem)
                }
            }
            SettingsField(L("Thay bằng")) {
                Picker(L("Thay bằng"), selection: $type) {
                    ForEach(SnippetType.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            contentField
            if !categories.isEmpty {
                SettingsField(L("Danh mục")) {
                    Picker(L("Danh mục"), selection: $category) {
                        Text(L("Không có")).tag(UUID?.none)
                        Divider()
                        ForEach(categories) { Label($0.name, systemImage: $0.icon).tag(UUID?.some($0.id)) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
        .onChange(of: type) { old, new in
            // A format to start from, unless something has been written.
            if text.isEmpty || content == old.defaultFormat { content = new.defaultFormat ?? "" }
        }
        .onAppear {
            let macros = MacroStorage.load()
            let own = index(in: macros)
            otherShortcuts = Set(macros.indices.filter { $0 != own }.map { macros[$0].shortcut.lowercased() })
            isShortcutFocused = true
        }
        .alert(L("Không thể lưu gõ tắt"), isPresented: $hasFailed) {
            Button("OK") {}
        }
    }

    @ViewBuilder
    private var contentField: some View {
        switch type {
        case .static, .systemTextReplacement:
            SettingsField(L("Nội dung")) {
                SettingsTextEditor(text: $content, placeholder: "by the way", minHeight: 96)
            }
        case .date, .time, .datetime:
            SettingsField(
                L("Định dạng"),
                caption: text.isEmpty
                    ? type.helpText
                    : "\(type.helpText)\n\(L("Gõ lúc này sẽ ra “\(EngineMacroSnippetRuntime.formatted(text, date: .now))”"))"
            ) {
                TextField(type.defaultFormat ?? "", text: $content)
            }
        case .random:
            SettingsField(L("Các giá trị"), caption: type.helpText) {
                TextField(L("giá trị 1, giá trị 2, giá trị 3"), text: $content)
            }
        case .counter:
            SettingsField(L("Chữ đứng trước số"), caption: type.helpText) {
                TextField("HD", text: $content)
            }
        case .clipboard:
            Text(type.helpText)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // One form of every letter, so that the engine finds what was typed.
    private var name: String { shortcut.trimmingCharacters(in: .whitespaces).precomposedStringWithCanonicalMapping }
    private var text: String { content.trimmingCharacters(in: .whitespaces).precomposedStringWithCanonicalMapping }

    private var problem: String? {
        if name.contains(where: \.isWhitespace) { return L("Chữ viết tắt không có dấu cách") }
        if otherShortcuts.contains(name.lowercased()) { return L("Đã có gõ tắt “\(name)”") }
        // As much as the engine takes.
        if name.utf8.count > 255 || text.utf8.count > 65535 { return L("Nội dung quá dài") }
        return nil
    }

    /// Lists from old versions have no ids; there the shortcut tells.
    private func index(in macros: [MacroItem]) -> Int? {
        guard let editingMacro else { return nil }
        return macros.firstIndex { $0.id == editingMacro.id }
            ?? macros.firstIndex { $0.shortcut.lowercased() == editingMacro.shortcut.lowercased() }
    }

    private func save() {
        var macros = MacroStorage.load()
        let saved: UUID
        let action: String
        if let index = index(in: macros) {
            macros[index].shortcut = name
            macros[index].expansion = text
            macros[index].categoryId = category
            macros[index].snippetType = type
            (saved, action) = (macros[index].id, MacroUpdateAction.edited)
        } else {
            let macro = MacroItem(shortcut: name, expansion: text, categoryId: category, snippetType: type)
            macros.append(macro)
            (saved, action) = (macro.id, MacroUpdateAction.added)
            // Nobody adds one to leave it unused.
            if !appState.useMacro { appState.useMacro = true }
        }
        macros.sort { $0.shortcut.localizedCompare($1.shortcut) == .orderedAscending }
        guard MacroStorage.save(macros) != nil else {
            hasFailed = true
            return
        }
        MacroStorage.postUpdated(macroId: saved, action: action)
        dismiss()
    }
}

#Preview {
    MacroEditorView()
        .environment(AppState.shared)
}
