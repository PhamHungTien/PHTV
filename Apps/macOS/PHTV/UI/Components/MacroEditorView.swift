//
//  MacroEditorView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

struct MacroEditorView: View {
    @Binding var isPresented: Bool
    @Environment(AppState.self) private var appState
    @State private var macroName: String
    @State private var macroCode: String
    @FocusState private var isContentFocused: Bool
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var selectedCategoryId: UUID?
    @State private var snippetType: SnippetType
    @State private var conflicts: [(MacroItem, ConflictType)] = []  // MACRO INTELLIGENCE

    // Edit mode support
    let editingMacro: MacroItem?
    var isEditMode: Bool { editingMacro != nil }

    // Category support - user categories only
    let categories: [MacroCategory]
    let defaultCategoryId: UUID?

    init(
        isPresented: Binding<Bool>,
        editingMacro: MacroItem? = nil,
        categories: [MacroCategory] = [],
        defaultCategoryId: UUID? = nil
    ) {
        self._isPresented = isPresented
        self.editingMacro = editingMacro
        self.categories = categories
        self.defaultCategoryId = defaultCategoryId

        // Initialize state with editing macro values or empty
        _macroName = State(initialValue: editingMacro?.shortcut ?? "")
        _macroCode = State(initialValue: editingMacro?.expansion ?? "")
        _selectedCategoryId = State(initialValue: editingMacro?.categoryId ?? defaultCategoryId)
        _snippetType = State(initialValue: editingMacro?.snippetType ?? .static)
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text(isEditMode ? L("Chỉnh sửa gõ tắt") : L("Thêm gõ tắt mới"))
                    .font(.headline)
                Spacer()
                Button(L("Đóng")) {
                    isPresented = false
                }
            }

            Form {
                Section(L("Tên gõ tắt")) {
                    TextField(L("Ví dụ: tvn (Việt Nam)"), text: $macroName)
                        .settingsTextField()
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: macroName) { _, _ in
                            updateConflicts()
                        }
                }

                // MACRO INTELLIGENCE: Conflict warnings
                if !conflicts.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(conflicts, id: \.0.id) { conflict in
                                HStack(spacing: 8) {
                                    Image(systemName: conflict.1.icon)
                                        .foregroundStyle(conflictColor(conflict.1))
                                        .font(.system(size: 14))

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(conflictMessage(conflict))
                                            .font(.caption)
                                            .foregroundStyle(.primary)

                                        Text("'\(conflict.0.shortcut)' → '\(conflict.0.expansion)'")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        .padding(.vertical, 4)
                    } header: {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(L("Cảnh báo xung đột"))
                        }
                        .font(.caption)
                    }
                }

                Section(L("Loại nội dung")) {
                    Picker(L("Loại"), selection: $snippetType) {
                        ForEach(SnippetType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                    .glassMenuPickerStyle()

                    Text(snippetType.helpText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section(snippetType == .static ? L("Nội dung") : (snippetType == .clipboard ? L("Ghi chú") : L("Định dạng"))) {
                    if snippetType == .clipboard {
                        Text(L("Nội dung từ clipboard sẽ được dán tự động"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                    } else {
                        TextEditor(text: $macroCode)
                            .frame(minHeight: snippetType == .static ? 100 : 60)
                            .font(.system(.body, design: .monospaced))
                            .scrollContentBackground(.hidden)
                            .roundedTextArea()
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .focused($isContentFocused)
                            .overlay {
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(
                                        isContentFocused ? Color.accentColor : Color.primary.opacity(colorSchemeContrast == .increased ? 0.6 : 0.25),
                                        lineWidth: isContentFocused ? 2 : 1
                                    )
                                    .allowsHitTesting(false)
                            }
                            .accessibilityLabel(snippetType == .static ? L("Nội dung gõ tắt") : L("Định dạng gõ tắt"))

                        if snippetType != .static {
                            Text(L("Gợi ý: %@", "\(snippetType.placeholder)"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // Category picker - only show if there are custom categories
                if !categories.isEmpty {
                    Section(L("Danh mục")) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                // "None" option - uncategorized
                                Button {
                                    withAnimation(.easeInOut(duration: 0.15)) {
                                        selectedCategoryId = nil
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "tag.slash")
                                            .font(.system(size: 12))
                                        Text(L("Không có"))
                                            .font(.subheadline)
                                    }
                                }
                                .settingsControlButtonStyle(isProminent: selectedCategoryId == nil)
                                .controlSize(.small)
                                .tint(.gray)

                                // User categories
                                ForEach(categories) { category in
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.15)) {
                                            selectedCategoryId = category.id
                                        }
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: category.icon)
                                                .font(.system(size: 12))
                                            Text(category.name)
                                                .font(.subheadline)
                                        }
                                    }
                                    .settingsControlButtonStyle(isProminent: selectedCategoryId == category.id)
                                    .controlSize(.small)
                                    .tint(category.swiftUIColor)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }

            HStack {
                Spacer()
                Button(L("Hủy"), role: .cancel) {
                    isPresented = false
                }
                Button(L("Lưu")) {
                    saveMacro()
                }
                .adaptiveProminentButtonStyle()
                .tint(.accentColor)
                .disabled(macroName.isEmpty || (snippetType != .clipboard && macroCode.isEmpty))
            }
            .padding()
        }
        .padding()
        .frame(minWidth: 400, minHeight: categories.isEmpty ? 300 : 360)
        .alert(L("Lỗi"), isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(errorMessage)
        }
        .task {
            // MACRO INTELLIGENCE: Check conflicts when opening editor
            updateConflicts()
        }
    }

    private func saveMacro() {
        // Validate input
        guard !macroName.trimmingCharacters(in: .whitespaces).isEmpty else {
            errorMessage = L("Vui lòng nhập tên gõ tắt")
            showError = true
            return
        }

        // For clipboard type, content is not required
        if snippetType != .clipboard {
            guard !macroCode.trimmingCharacters(in: .whitespaces).isEmpty else {
                errorMessage = L("Vui lòng nhập nội dung")
                showError = true
                return
            }
        }

        // Load existing macros
        var macros = MacroStorage.load()
        var trimmedName = macroName.trimmingCharacters(in: .whitespaces)
        var trimmedCode = macroCode.trimmingCharacters(in: .whitespaces)
        // Normalize Unicode to NFC to avoid duplicate variants and ensure stable encoding
        trimmedName = (trimmedName as NSString).precomposedStringWithCanonicalMapping
        trimmedCode = (trimmedCode as NSString).precomposedStringWithCanonicalMapping

        var savedMacroId: UUID?
        var action: String = ""

        if isEditMode {
            guard let editingMacro else {
                errorMessage = L("Không tìm thấy gõ tắt để chỉnh sửa")
                showError = true
                return
            }

            // EDIT MODE: Prefer matching by id to allow renaming
            let matchById = macros.firstIndex(where: { $0.id == editingMacro.id })
            let matchByName = macros.firstIndex(where: {
                $0.shortcut.lowercased() == editingMacro.shortcut.lowercased()
            })

            guard let index = matchById ?? matchByName else {
                errorMessage = L("Không tìm thấy gõ tắt để chỉnh sửa")
                showError = true
                return
            }

            // Prevent duplicate names when renaming
            if trimmedName.lowercased() != editingMacro.shortcut.lowercased(),
               macros.contains(where: {
                   $0.id != editingMacro.id &&
                   $0.shortcut.lowercased() == trimmedName.lowercased()
               }) {
                errorMessage = L("Gõ tắt '%@' đã tồn tại", "\(trimmedName)")
                showError = true
                return
            }

            PHTVLogger.shared.macro("[MacroEditor] Editing existing macro")
            macros[index].shortcut = trimmedName
            macros[index].expansion = trimmedCode
            macros[index].categoryId = selectedCategoryId
            macros[index].snippetType = snippetType
            savedMacroId = editingMacro.id
            action = MacroUpdateAction.edited
            PHTVLogger.shared.macro("[MacroEditor] Updated macro (type=\(snippetType.rawValue))")
        } else {
            // ADD MODE: Check if macro already exists
            if macros.contains(where: { $0.shortcut.lowercased() == trimmedName.lowercased() }) {
                errorMessage = L("Gõ tắt '%@' đã tồn tại", "\(trimmedName)")
                showError = true
                return
            }

            // Add new macro
            let newMacro = MacroItem(
                shortcut: trimmedName,
                expansion: trimmedCode,
                categoryId: selectedCategoryId,
                snippetType: snippetType)
            macros.append(newMacro)
            savedMacroId = newMacro.id
            action = MacroUpdateAction.added
            PHTVLogger.shared.macro("[MacroEditor] Added macro (type=\(snippetType.rawValue))")

            // Auto-enable macro feature when creating first macro
            if !appState.useMacro {
                appState.useMacro = true
                PHTVLogger.shared.macro("[MacroEditor] Auto-enabled macro feature")
            }
        }

        // Sort macros by shortcut for stable order
        macros.sort { $0.shortcut.localizedCompare($1.shortcut) == .orderedAscending }

        // Save to UserDefaults atomically then notify immediately (no artificial delay)
        if let encoded = MacroStorage.save(macros) {
            PHTVLogger.shared.macro("[MacroEditor] Saved \(macros.count) macros to UserDefaults")
            PHTVLogger.shared.debug("[MacroEditor] macroList data size: \(encoded.count) bytes")

            // Post notification with macro ID and action for animation
            if let savedMacroId {
                MacroStorage.postUpdated(macroId: savedMacroId, action: action)
                PHTVLogger.shared.macro("[MacroEditor] Change notification posted (action=\(action))")
            } else {
                MacroStorage.postUpdated()
                PHTVLogger.shared.macro("[MacroEditor] Notification posted")
            }

            // Close the editor promptly
            isPresented = false
        } else {
            errorMessage = L("Không thể lưu gõ tắt")
            showError = true
            PHTVLogger.shared.error("[MacroEditor] Failed to encode macros")
        }
    }

    // MARK: - MACRO INTELLIGENCE: Conflict Detection

    private func updateConflicts() {
        guard !macroName.trimmingCharacters(in: .whitespaces).isEmpty else {
            conflicts = []
            return
        }

        let trimmedName = macroName.trimmingCharacters(in: .whitespaces)
        let allMacros = MacroStorage.load()

        // Create a temporary macro to check conflicts
        let tempMacro = MacroItem(
            shortcut: trimmedName,
            expansion: macroCode,
            categoryId: selectedCategoryId,
            snippetType: snippetType
        )

        // Find conflicts, excluding the macro being edited
        conflicts = tempMacro.findConflicts(in: allMacros)
            .filter { conflict in
                // Exclude self when editing
                if let editingMacro = editingMacro {
                    return conflict.0.id != editingMacro.id
                }
                return true
            }
    }

    private func conflictColor(_ type: ConflictType) -> Color {
        switch type {
        case .exactDuplicate: return .red
        case .thisIsPrefix: return .orange
        case .otherIsPrefix: return .yellow
        }
    }

    private func conflictMessage(_ conflict: (MacroItem, ConflictType)) -> String {
        switch conflict.1 {
        case .exactDuplicate:
            return L("Trùng lặp hoàn toàn")
        case .thisIsPrefix:
            return L("Gõ tắt này là tiền tố của '%@'", "\(conflict.0.shortcut)")
        case .otherIsPrefix:
            return L("'%@' là tiền tố của gõ tắt này", "\(conflict.0.shortcut)")
        }
    }
}
