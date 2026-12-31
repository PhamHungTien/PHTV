//
//  SettingsBackupCard.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

/// Writes the settings, shortcuts and Clipboard data to a file and reads them back.
struct SettingsBackupCard: View {
    @Environment(AppState.self) private var appState
    @State private var exportBackup = SettingsBackup(version: SettingsBackup.currentVersion, exportDate: "")
    @State private var importData: SettingsBackup?
    @State private var showingExportSheet = false
    @State private var showingImportSheet = false
    @State private var showingImportConfirm = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var showSuccess = false
    @State private var successMessage = ""

    var body: some View {
        SettingsCard(L("Sao lưu")) {
            SettingsActionRow(
                title: L("Xuất cấu hình"),
                caption: L("Cài đặt, gõ tắt và dữ liệu Clipboard"),
                button: L("Xuất…"),
                action: export
            )
            .fileExporter(
                isPresented: $showingExportSheet,
                document: SettingsBackupDocument(backup: exportBackup),
                contentType: .json,
                defaultFilename: "phtv-backup-\(Self.today).json",
                onCompletion: handleExport
            )
            SettingsDivider()
            SettingsActionRow(
                title: L("Nhập cấu hình"),
                caption: L("Khôi phục từ tệp đã xuất"),
                button: L("Nhập…"),
                action: { showingImportSheet = true }
            )
            .fileImporter(
                isPresented: $showingImportSheet,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false,
                onCompletion: handleImport
            )
        }
        .alert(L("Nhập cài đặt?"), isPresented: $showingImportConfirm, presenting: importData) { backup in
            Button(L("Hủy"), role: .cancel) { importData = nil }
            Button(L("Nhập")) { applyBackup(backup) }
        } message: { backup in
            Text(L("Bản sao lưu từ \(backup.exportDate)\n• \(backup.macros?.count ?? 0) gõ tắt\n• \(backup.clipboardHistory?.count ?? 0) mục lịch sử Clipboard\n• \(backup.clipboardLibrary?.items.count ?? 0) mục đã lưu\n\nCác phần có trong file sẽ thay thế dữ liệu tương ứng. File cũ không xóa phần bị thiếu."))
        }
        .alert(L("Lỗi"), isPresented: $showError) {
            Button("OK") {}
        } message: {
            Text(errorMessage)
        }
        .alert(L("Thành công"), isPresented: $showSuccess) {
            Button("OK") {}
        } message: {
            Text(successMessage)
        }
    }

    private static var today: String {
        Date.now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
    }

    private func export() {
        do {
            appState.flushPendingSettingsForWindowClose()
            try ClipboardHistoryManager.shared.validateBackupReadiness()
            exportBackup = try SettingsBackupService().create()
            exportBackup.smartSwitchData = PHTVSmartSwitchRuntimeService.snapshotData()
            showingExportSheet = true
        } catch {
            fail(error.localizedDescription)
        }
    }

    private func handleExport(_ result: Result<URL, Error>) {
        switch result {
        case .success:
            successMessage = L("Đã xuất dữ liệu thành công!") + externalFilesWarning(exportBackup)
            showSuccess = true
        case .failure(let error):
            if (error as? CocoaError)?.code == .userCancelled { return }
            fail(L("Không thể xuất file: \(error.localizedDescription)"))
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                importData = try SettingsBackupService.read(url)
                showingImportConfirm = true
            } catch {
                fail(L("File không hợp lệ: \(error.localizedDescription)"))
            }
        case .failure(let error):
            if (error as? CocoaError)?.code == .userCancelled { return }
            fail(L("Không thể mở file: \(error.localizedDescription)"))
        }
    }

    private func fail(_ message: String) {
        errorMessage = message
        showError = true
    }

    private func externalFilesWarning(_ backup: SettingsBackup) -> String {
        guard backup.externalFileReferenceCount > 0 else { return "" }
        return L("\nCó \(backup.externalFileReferenceCount) tham chiếu tới file bên ngoài chưa được PHTV lưu bản sao; cần giữ hoặc chuyển các file gốc riêng.")
    }

    private func applyBackup(_ backup: SettingsBackup) {
        SettingsObserver.shared.suspendNotifications(for: 1.0)
        let defaults = UserDefaults.standard

        appState.flushPendingSettingsForWindowClose()
        ClipboardMonitor.shared.stopMonitoring()
        defer {
            if appState.enableClipboardHistory { ClipboardMonitor.shared.startMonitoring() }
        }
        do {
            try SettingsBackupService().apply(backup)
        } catch {
            if error as? BackupError == .rollbackFailed { SettingsBackupService.stopToProtectData(after: error) }
            fail(error.localizedDescription)
            return
        }
        defaults.enforceStableUpdateChannel()
        PHTVSmartSwitchPersistenceService.invalidatePendingWrites()
        var systemWarning = ""
        if let requested = backup.settings?[UserDefaultsKey.runOnStartup] {
            do {
                let enabled = (requested.value as? NSNumber)?.boolValue ?? false
                if enabled {
                    if SMAppService.mainApp.status != .enabled && SMAppService.mainApp.status != .requiresApproval {
                        try SMAppService.mainApp.register()
                    }
                }
                else if SMAppService.mainApp.status != .notRegistered { try SMAppService.mainApp.unregister() }
                if SMAppService.mainApp.status == .requiresApproval {
                    systemWarning = L("\nHãy cho phép khởi động cùng macOS trong Login Items.")
                }
            } catch {
                systemWarning = L("\nDữ liệu đã nhập, nhưng chưa áp dụng được Login Items: \(error.localizedDescription)")
            }
        }
        PHTVSmartSwitchRuntimeService.loadFromPersistedData()

        // Reload all settings
        appState.loadSettings()
        if backup.clipboardHistory != nil || backup.clipboardLibrary != nil {
            ClipboardHistoryManager.shared.reloadAfterBackupImport()
        }
        ClipboardItemHotkeyManager.shared.refreshRegistrations()
        if !ClipboardItemHotkeyManager.shared.unavailableHotkeys.isEmpty {
            systemWarning += L("\nMột số phím tắt Clipboard đang trùng hoặc không khả dụng trên máy này; hãy kiểm tra lại trong Clipboard.")
        }

        // Notify all components
        NotificationCenter.default.post(name: NotificationName.macrosUpdated, object: nil)
        NotificationCenter.default.post(name: NotificationName.customDictionaryUpdated, object: nil)
        NotificationCenter.default.post(name: NotificationName.excludedAppsChanged, object: nil)
        NotificationCenter.default.post(name: NotificationName.sendKeyStepByStepAppsChanged, object: nil)
        NotificationCenter.default.post(name: NotificationName.clipboardHotkeySettingsChanged, object: nil)
        NotificationCenter.default.post(name: NotificationName.upperCaseExcludedAppsChanged, object: nil)
        NotificationCenter.default.post(name: NotificationName.phtvSettingsChanged, object: nil)
        NotificationCenter.default.post(
            name: NotificationName.hotkeyChanged,
            object: NSNumber(value: defaults.integer(forKey: UserDefaultsKey.switchKeyStatus))
        )
        NotificationCenter.default.post(name: NotificationName.emojiHotkeySettingsChanged, object: nil)

        importData = nil
        successMessage = L("Đã nhập dữ liệu thành công!") + systemWarning + externalFilesWarning(backup)
        showSuccess = true
    }
}

struct SettingsBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var backup: SettingsBackup

    init(backup: SettingsBackup) {
        self.backup = backup
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        backup = try SettingsBackupService.decode(data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try SettingsBackupSchema.validate(backup)
        let data = try encoder.encode(backup)
        guard data.count <= 512 * 1024 * 1024 else { throw BackupError.invalid(L("file vượt 512 MB")) }
        return FileWrapper(regularFileWithContents: data)
    }
}
