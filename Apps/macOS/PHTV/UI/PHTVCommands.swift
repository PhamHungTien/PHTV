import SwiftUI

/// App menus use the responder chain for standard editing and window commands.
@MainActor
struct PHTVCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    @Bindable private var appState = AppState.shared

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button(L("Giới thiệu PHTV")) {
                SettingsWindowOpener.requestOpenWindow(tab: .about)
            }
        }

        CommandGroup(replacing: .appSettings) {
            Button(L("Cài đặt PHTV...")) { openWindow(id: SettingsWindowHelper.windowID) }
                .keyboardShortcut(",", modifiers: .command)
        }

        CommandGroup(replacing: .appTermination) {
            Button(L("Thoát hoàn toàn PHTV")) { NSApp.terminate(nil) }
                .keyboardShortcut("q", modifiers: .command)
                .help(L("Dừng bộ gõ và gỡ biểu tượng khỏi thanh menu. Dùng ⌘W để chỉ đóng Cài đặt."))
        }

        CommandGroup(after: .appSettings) {
            Button(L("Kiểm tra cập nhật...")) {
                NotificationCenter.default.post(name: NotificationName.sparkleManualCheck, object: nil)
            }
        }

        CommandGroup(after: .sidebar) {
            Menu(L("Các mục cài đặt")) {
                ForEach(SettingsTabSection.allCases) { section in
                    Section(section.title) {
                        ForEach(section.tabs) { tab in
                            Button(tab.title + "...") {
                                SettingsWindowOpener.requestOpenWindow(tab: tab)
                            }
                        }
                    }
                }
            }
        }

        CommandMenu(L("Bộ gõ")) {
            Toggle(L("Gõ tiếng Việt"), isOn: Binding(
                get: { appState.isEnabled },
                set: { enabled in
                    guard !enabled || !PHTVManager.isEnglishLanguageLocked() else { return }
                    AppDelegate.current()?.rememberExplicitLanguageChoiceDuringNonLatinInput(enabled ? 1 : 0)
                    appState.isEnabled = enabled
                }
            ))
            Divider()
            Picker(L("Kiểu gõ"), selection: $appState.inputMethod) {
                ForEach(InputMethod.allCases) { method in
                    Text(method.displayName).tag(method)
                }
            }
            Picker(L("Bảng mã"), selection: $appState.codeTable) {
                ForEach(CodeTable.allCases) { table in
                    Text(table.displayName).tag(table)
                }
            }
            Divider()
            Toggle(L("Kiểm tra chính tả"), isOn: $appState.checkSpelling)
            Toggle(L("Gõ nhanh Telex"), isOn: $appState.quickTelex)
            Toggle(L("Bật gõ tắt"), isOn: $appState.useMacro)
        }

        CommandMenu(L("Công cụ")) {
            Button(L("Mở PHTV Picker")) { EmojiHotkeyBridge.openEmojiPicker() }
            Button(L("Mở Clipboard")) { ClipboardHistoryManager.shared.show() }
            Divider()
            Button(L("Chuyển đổi bảng mã...")) { SettingsWindowOpener.requestOpenWindow(tab: .convertTool) }
            Button(L("Quản lý gõ tắt...")) { SettingsWindowOpener.requestOpenWindow(tab: .macro) }
            Button(L("Lau bàn phím...")) { SettingsWindowOpener.requestOpenWindow(tab: .keyboardCleaning) }
            if PHTVKeyboardCleaningService.isCleaningActive() {
                Button(L("Dừng lau bàn phím")) { PHTVKeyboardCleaningService.stopCleaning() }
            }
        }

        CommandGroup(replacing: .help) {
            Link(L("Hướng dẫn sử dụng PHTV"), destination: URL(string: "https://phamhungtien.com/PHTV/")!)
            Button(L("Báo lỗi...")) { SettingsWindowOpener.requestOpenWindow(tab: .bugReport) }
            Button(L("Ủng hộ PHTV...")) { SettingsWindowOpener.requestDonatePopover() }
        }
    }
}
