//
//  MacroSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Observation
import SwiftUI
import UniformTypeIdentifiers

/// Short words that PHTV writes out in full.
struct MacroSettingsView: View {
    @Environment(AppState.self) private var appState
    @State private var macros: [MacroItem] = []
    @State private var systemReplacementCount = 0
    @State private var selectedCategory: UUID?
    @State private var editor: Editor?
    /// The macro just added or changed.
    @State private var highlightedMacro: UUID?
    @State private var deletedMacro: DeletedMacro?

    @State private var isExporting = false
    @State private var isImporting = false
    @State private var exportDocument = MacroExportDocument(data: Data())
    @State private var fileError: String?
    private var bindable: Bindable<AppState> { Bindable(appState) }

    private static var cachedMacrosData: Data?
    private static var cachedMacros: [MacroItem] = []

    private enum Editor: Identifiable {
        case newMacro
        case macro(MacroItem)
        case newCategory
        case category(MacroCategory)

        var id: String {
            switch self {
            case .newMacro: "newMacro"
            case .macro(let macro): macro.id.uuidString
            case .newCategory: "newCategory"
            case .category(let category): category.id.uuidString
            }
        }
    }

    private struct DeletedMacro {
        let macro: MacroItem
        let index: Int
    }

    private var shownMacros: [MacroItem] {
        guard let selectedCategory else { return macros }
        return macros.filter { $0.categoryId == selectedCategory }
    }

    var body: some View {
        SettingsPage {
            SettingsCard {
                SettingsToggleRow(
                    title: L("Bật gõ tắt"),
                    caption: L("Gõ chữ viết tắt rồi nhấn phím cách, PHTV viết ra đầy đủ"),
                    isOn: bindable.useMacro
                )
            }
            // The list can be looked after while it is not in use.
            listCard
            Group {
                optionsCard
                excludedAppsCard
            }
            .disabled(!appState.useMacro)
            .opacity(appState.useMacro ? 1 : 0.5)
        }
        .sheet(item: $editor, content: editorView)
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "phtv-macros.json",
            onCompletion: handleExport
        )
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.json, .commaSeparatedText, .plainText],
            allowsMultipleSelection: false,
            onCompletion: handleImport
        )
        .alert(
            L("Không thể xử lý file"),
            isPresented: Binding(get: { fileError != nil }, set: { if !$0 { fileError = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(fileError ?? "")
        }
        .task {
            loadMacros()
            refreshSystemReplacementCount()
            for await update in NotificationCenter.default.notifications(named: NotificationName.macrosUpdated) {
                handleUpdate(macro: update.userInfo?[NotificationUserInfoKey.macroId] as? UUID)
            }
        }
        .task(id: highlightedMacro) {
            guard highlightedMacro != nil, (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            withAnimation { highlightedMacro = nil }
        }
        .task(id: deletedMacro?.macro.id) {
            guard deletedMacro != nil, (try? await Task.sleep(for: .seconds(10))) != nil else { return }
            withAnimation { deletedMacro = nil }
        }
    }

    // MARK: - List

    private var listCard: some View {
        SettingsCard(
            L("Danh sách gõ tắt"),
            accessory: {
                Button { editor = .newMacro } label: {
                    Label(L("Thêm"), systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel(L("Thêm gõ tắt"))
            }
        ) {
            if !appState.macroCategories.isEmpty || !macros.isEmpty {
                categories
                SettingsDivider()
            }
            if shownMacros.isEmpty {
                emptyList
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(shownMacros) { macro in
                        MacroRow(
                            macro: macro,
                            category: appState.macroCategories.first { $0.id == macro.categoryId },
                            isHighlighted: macro.id == highlightedMacro,
                            onEdit: { editor = .macro(macro) },
                            onDelete: { delete(macro) }
                        )
                        if macro.id != shownMacros.last?.id {
                            SettingsDivider()
                        }
                    }
                }
            }
            SettingsDivider()
            listFooter
        }
    }

    private var categories: some View {
        SettingsFlowLayout(spacing: 6) {
            MacroCategoryChip(
                name: L("Tất cả"), count: macros.count, isSelected: selectedCategory == nil,
                action: { selectedCategory = nil }
            )
            ForEach(appState.macroCategories) { category in
                MacroCategoryChip(
                    name: category.name, icon: category.icon, color: category.swiftUIColor,
                    count: macros.count { $0.categoryId == category.id },
                    isSelected: selectedCategory == category.id,
                    action: { selectedCategory = category.id }
                )
                .contextMenu { categoryActions(category) }
            }
            if let category = appState.macroCategories.first(where: { $0.id == selectedCategory }) {
                Menu {
                    categoryActions(category)
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(L("Sửa hoặc xoá danh mục \(category.name)"))
                .accessibilityLabel(L("Sửa hoặc xoá danh mục \(category.name)"))
            }
            Button { editor = .newCategory } label: {
                Label(L("Danh mục mới"), systemImage: "plus")
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
            .help(L("Thêm danh mục để xếp gõ tắt theo nhóm"))
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func categoryActions(_ category: MacroCategory) -> some View {
        Button(L("Sửa danh mục…")) { editor = .category(category) }
        // The shortcuts in it stay, without a category.
        Button(L("Xóa danh mục, giữ các gõ tắt"), role: .destructive) { delete(category) }
    }

    private var emptyList: some View {
        VStack(spacing: 10) {
            Text(selectedCategory == nil ? L("Chưa có gõ tắt") : L("Danh mục trống"))
                .foregroundStyle(.secondary)
            Button(selectedCategory == nil ? L("Tạo gõ tắt đầu tiên") : L("Thêm gõ tắt")) { editor = .newMacro }
                .adaptiveProminentButtonStyle()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private var listFooter: some View {
        HStack(spacing: 14) {
            Button(L("Nhập từ tệp…")) { isImporting = true }
            Button(L("Xuất ra tệp…"), action: exportMacros)
                .disabled(macros.isEmpty)
            Spacer(minLength: 0)
            if let deletedMacro {
                Text(L("Đã xóa “\(deletedMacro.macro.shortcut)”"))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Button(L("Hoàn tác"), action: undoDelete)
                    .keyboardShortcut("z", modifiers: .command)
            }
        }
        .buttonStyle(.link)
        .font(.callout)
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
    }

    // MARK: - Options

    private var optionsCard: some View {
        SettingsCard(L("Tùy chọn")) {
            SettingsToggleRow(title: L("Gõ tắt trong chế độ tiếng Anh"), isOn: bindable.useMacroInEnglishMode)
            SettingsDivider()
            SettingsToggleRow(
                title: L("Viết hoa theo chữ đã gõ"),
                caption: "btw → by the way, Btw → By the way, BTW → BY THE WAY",
                isOn: bindable.autoCapsMacro
            )
            SettingsDivider()
            SettingsRow(
                title: L("Dùng Thay thế văn bản của macOS"),
                caption: appState.useSystemTextReplacements
                    ? L("Đang dùng thêm \(systemReplacementCount) mục")
                    : L("Lấy từ cài đặt Bàn phím của macOS, không ghi đè gõ tắt của bạn")
            ) {
                if appState.useSystemTextReplacements {
                    Button(L("Làm mới"), action: refreshSystemReplacements)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
                Toggle(L("Dùng Thay thế văn bản của macOS"), isOn: bindable.useSystemTextReplacements)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
        }
    }

    private var excludedAppsCard: some View {
        SettingsCard(
            L("Loại trừ gõ tắt khỏi ứng dụng"),
            accessory: { AddAppMenu(onAdd: excludeApp) }
        ) {
            AppList(
                apps: appState.macroExcludedApps,
                emptyText: L("Thêm ứng dụng không muốn dùng gõ tắt"),
                onRemove: { app in appState.macroExcludedApps.removeAll { $0.id == app.id } }
            )
        }
    }

    private func excludeApp(_ app: MacroExcludedApp) {
        guard !appState.macroExcludedApps.contains(where: {
            $0.bundleIdentifier.caseInsensitiveCompare(app.bundleIdentifier) == .orderedSame
        }) else { return }
        appState.macroExcludedApps.append(app)
    }

    // MARK: - Editing

    @ViewBuilder
    private func editorView(_ editor: Editor) -> some View {
        let isPresented = Binding(get: { self.editor != nil }, set: { if !$0 { self.editor = nil } })
        switch editor {
        case .newMacro:
            MacroEditorView(
                isPresented: isPresented,
                categories: appState.macroCategories,
                defaultCategoryId: selectedCategory
            )
            .environment(appState)
        case .macro(let macro):
            MacroEditorView(isPresented: isPresented, editingMacro: macro, categories: appState.macroCategories)
                .environment(appState)
        case .newCategory:
            MacroCategoryEditorView(editingCategory: nil, existingCategories: appState.macroCategories) { category in
                appState.macroCategories.append(category)
                appState.saveSettings()
                selectedCategory = category.id
            }
        case .category(let category):
            MacroCategoryEditorView(editingCategory: category, existingCategories: appState.macroCategories) { edited in
                guard let index = appState.macroCategories.firstIndex(where: { $0.id == edited.id }) else { return }
                appState.macroCategories[index] = edited
                appState.saveSettings()
            }
        }
    }

    private func delete(_ macro: MacroItem) {
        guard let index = macros.firstIndex(where: { $0.id == macro.id }) else { return }
        withAnimation {
            macros.remove(at: index)
            deletedMacro = DeletedMacro(macro: macro, index: index)
        }
        saveMacros()
    }

    private func undoDelete() {
        guard let deleted = deletedMacro else { return }
        withAnimation {
            macros.insert(deleted.macro, at: min(deleted.index, macros.count))
            deletedMacro = nil
            highlightedMacro = deleted.macro.id
        }
        saveMacros()
    }

    private func delete(_ category: MacroCategory) {
        for index in macros.indices where macros[index].categoryId == category.id {
            macros[index].categoryId = nil
        }
        saveMacros()
        appState.macroCategories.removeAll { $0.id == category.id }
        appState.saveSettings()
        selectedCategory = nil
    }

    // MARK: - Storage

    private func handleUpdate(macro: UUID?) {
        withAnimation {
            loadMacros()
            if let macro { highlightedMacro = macro }
        }
        refreshSystemReplacementCount()
    }

    private func loadMacros() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: UserDefaultsKey.macroList), Self.cachedMacrosData == data {
            macros = Self.cachedMacros
            return
        }
        macros = MacroStorage.load(defaults: defaults)
        Self.cachedMacros = macros
        Self.cachedMacrosData = defaults.data(forKey: UserDefaultsKey.macroList)
    }

    private func saveMacros() {
        guard let encoded = MacroStorage.save(macros) else {
            PHTVLogger.shared.error("[MacroSettings] Failed to encode macros")
            return
        }
        Self.cachedMacros = macros
        Self.cachedMacrosData = encoded
        MacroStorage.postUpdated()
    }

    private func refreshSystemReplacementCount() {
        systemReplacementCount = PHTVSystemTextReplacementService.currentReplacementCount()
    }

    private func refreshSystemReplacements() {
        refreshSystemReplacementCount()
        NotificationCenter.default.post(name: NotificationName.macrosUpdated, object: nil)
    }

    // MARK: - Files

    private func exportMacros() {
        do {
            exportDocument = MacroExportDocument(
                data: try MacroTransferCodec.encode(macros: macros, categories: appState.macroCategories))
            isExporting = true
        } catch {
            fileError = L("Không thể tạo file xuất: \(error.localizedDescription)")
        }
    }

    private func handleExport(_ result: Result<URL, Error>) {
        guard case .failure(let error) = result, (error as? CocoaError)?.code != .userCancelled else { return }
        fileError = L("Không thể xuất file: \(error.localizedDescription)")
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                try importMacros(from: url)
            } catch {
                if error as? BackupError == .rollbackFailed { SettingsBackupService.stopToProtectData(after: error) }
                PHTVLogger.shared.error("[MacroSettings] Import failed: \(error.localizedDescription)")
                fileError = L("Không thể nhập file: \(error.localizedDescription)")
            }
        case .failure(let error):
            guard (error as? CocoaError)?.code != .userCancelled else { return }
            fileError = L("Không thể mở file: \(error.localizedDescription)")
        }
    }

    private func importMacros(from url: URL) throws {
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 64 * 1024 * 1024 else { throw BackupError.invalid(L("file gõ tắt vượt 64 MB")) }
        let archive = try MacroTransferCodec.decode(
            Data(contentsOf: url), json: url.pathExtension.lowercased() == "json")
        let merged = try MacroTransferCodec.merged(archive, macros: macros, categories: appState.macroCategories)
        appState.flushPendingSettingsForWindowClose()
        let backup = SettingsBackup(version: SettingsBackup.currentVersion, exportDate: "",
                                    macros: merged.macros, macroCategories: merged.categories)
        try SettingsBackupService().apply(backup)
        // Change live state only after both lists have committed successfully.
        appState.loadSettings()
        deletedMacro = nil
        macros = merged.macros
        Self.cachedMacros = macros
        Self.cachedMacrosData = UserDefaults.standard.data(forKey: UserDefaultsKey.macroList)
        MacroStorage.postUpdated()
    }
}

struct MacroExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Rows

/// Shows the shortcuts of one category, or all of them.
private struct MacroCategoryChip: View {
    let name: String
    var icon: String?
    var color: Color = .accentColor
    let count: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(color))
                }
                Text(name)
                Text("\(count)")
                    .monospacedDigit()
                    .opacity(0.65)
            }
            .font(.callout)
            .lineLimit(1)
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.07)), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct MacroRow: View {
    let macro: MacroItem
    let category: MacroCategory?
    let isHighlighted: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void
    @State private var isHovered = false

    /// The text of a snippet is a pattern, so say what it stands for as well.
    private var expansion: String {
        switch macro.snippetType {
        case .static, .systemTextReplacement: macro.expansion
        case .clipboard: macro.snippetType.displayName
        default: "\(macro.snippetType.displayName): \(macro.expansion)"
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(macro.shortcut)
                .fontWeight(.medium)
                .lineLimit(1)
                .frame(minWidth: 70, alignment: .leading)
            Image(systemName: "arrow.right")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(expansion)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(macro.expansion)
            if let category {
                Label(category.name, systemImage: category.icon)
                    .font(.caption)
                    .foregroundStyle(category.swiftUIColor)
                    .lineLimit(1)
            }
            Group {
                Button(action: onEdit) { Image(systemName: "pencil") }
                    .help(L("Sửa gõ tắt"))
                    .accessibilityLabel(L("Sửa \(macro.shortcut)"))
                Button(action: onDelete) {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(isHovered ? Color.red : .secondary)
                }
                .help(L("Xóa gõ tắt"))
                .accessibilityLabel(L("Xóa \(macro.shortcut)"))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .opacity(isHovered ? 1 : 0.65)
        }
        .padding(.vertical, 7)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.accentColor.opacity(isHighlighted ? 0.15 : 0))
                .padding(.horizontal, -8)
        }
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2, perform: onEdit)
        .contextMenu {
            Button(L("Sửa gõ tắt"), action: onEdit)
            Button(L("Xóa gõ tắt"), role: .destructive, action: onDelete)
        }
    }
}

#Preview {
    MacroSettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 800)
}
