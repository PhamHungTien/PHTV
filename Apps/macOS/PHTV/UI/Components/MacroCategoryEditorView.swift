//
//  MacroCategoryEditorView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// Adds a group for text shortcuts or changes one.
struct MacroCategoryEditorView: View {
    /// nil adds a new one.
    let editingCategory: MacroCategory?
    let existingCategories: [MacroCategory]
    let onSave: (MacroCategory) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var icon: String
    @State private var color: String
    @FocusState private var isNameFocused: Bool

    init(
        editingCategory: MacroCategory?,
        existingCategories: [MacroCategory],
        onSave: @escaping (MacroCategory) -> Void
    ) {
        self.editingCategory = editingCategory
        self.existingCategories = existingCategories
        self.onSave = onSave
        _name = State(initialValue: editingCategory?.name ?? "")
        _icon = State(initialValue: editingCategory?.icon ?? "folder.fill")
        _color = State(initialValue: editingCategory?.color ?? "#0066CC")
    }

    private static let icons = [
        "folder.fill", "tray.fill", "archivebox.fill", "doc.fill", "book.fill", "bookmark.fill",
        "tag.fill", "star.fill", "heart.fill", "briefcase.fill", "building.2.fill", "house.fill",
        "person.fill", "person.2.fill", "envelope.fill", "phone.fill", "bubble.left.fill", "ellipsis.bubble.fill",
        "cart.fill", "creditcard.fill", "banknote.fill", "gift.fill", "airplane", "car.fill",
        "leaf.fill", "flame.fill", "bolt.fill", "wrench.fill", "hammer.fill", "paintbrush.fill",
        "music.note", "gamecontroller.fill", "tv.fill", "desktopcomputer", "keyboard.fill", "terminal.fill",
    ]

    /// Dark enough for a white symbol.
    private static let colors = [
        "#0066CC", "#5856D6", "#7B3FA0", "#D63384", "#CC3333", "#E65C00",
        "#B8860B", "#2E8B57", "#008080", "#0097A7", "#007ACC", "#6B6B70",
    ]

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var tint: Color { Color(hex: color) ?? .accentColor }
    private var isTaken: Bool {
        existingCategories.contains {
            $0.id != editingCategory?.id && $0.name.lowercased() == trimmedName.lowercased()
        }
    }

    var body: some View {
        SettingsSheet(
            title: editingCategory == nil ? L("Thêm danh mục") : L("Sửa danh mục"),
            confirm: editingCategory == nil ? L("Thêm") : L("Lưu"),
            canConfirm: !trimmedName.isEmpty && !isTaken,
            onConfirm: save
        ) {
            HStack(spacing: 10) {
                symbol(icon, isSelected: true)
                    .accessibilityHidden(true)
                TextField(L("Tên danh mục"), text: $name)
                    .focused($isNameFocused)
            }
            if isTaken {
                SettingsWarning(L("Đã có danh mục “\(trimmedName)”"))
            }
            SettingsField(L("Màu")) {
                HStack(spacing: 0) {
                    ForEach(Self.colors, id: \.self) { choice in
                        Button { color = choice } label: {
                            Circle()
                                .fill(Color(hex: choice) ?? .accentColor)
                                .frame(width: 22, height: 22)
                                .overlay {
                                    if choice == color {
                                        Image(systemName: "checkmark")
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                    }
                                }
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(choice)
                        .accessibilityAddTraits(choice == color ? .isSelected : [])
                        if choice != Self.colors.last { Spacer(minLength: 0) }
                    }
                }
            }
            SettingsField(L("Biểu tượng")) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 9), spacing: 6) {
                    ForEach(Self.icons, id: \.self) { choice in
                        Button { icon = choice } label: { symbol(choice, isSelected: choice == icon) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(choice)
                            .accessibilityAddTraits(choice == icon ? .isSelected : [])
                    }
                }
            }
        }
        .onAppear { isNameFocused = true }
    }

    private func symbol(_ name: String, isSelected: Bool) -> some View {
        Image(systemName: name)
            .foregroundStyle(isSelected ? .white : tint)
            .frame(width: 34, height: 30)
            .background(
                isSelected ? AnyShapeStyle(tint) : AnyShapeStyle(.primary.opacity(0.05)),
                in: .rect(cornerRadius: 7)
            )
            .contentShape(.rect)
    }

    private func save() {
        onSave(
            editingCategory.map { MacroCategory(id: $0.id, name: trimmedName, icon: icon, color: color) }
                ?? MacroCategory(name: trimmedName, icon: icon, color: color))
        dismiss()
    }
}

#Preview {
    MacroCategoryEditorView(editingCategory: nil, existingCategories: []) { _ in }
}
