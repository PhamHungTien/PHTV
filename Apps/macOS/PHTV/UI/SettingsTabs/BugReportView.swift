//
//  BugReportView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import SwiftUI
import Carbon
import Darwin.Mach
import Observation

private enum BugSeverity: String, CaseIterable, Identifiable {
    case low = "low"
    case normal = "normal"
    case high = "high"
    case critical = "critical"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .low: return L("Nhẹ")
        case .normal: return L("Bình thường")
        case .high: return L("Nghiêm trọng")
        case .critical: return L("Khẩn cấp")
        }
    }

    var badge: String {
        switch self {
        case .low: return "🟢"
        case .normal: return "🟡"
        case .high: return "🟠"
        case .critical: return "🔴"
        }
    }
}

private enum BugArea: String, CaseIterable, Identifiable {
    case typing = "typing"
    case hotkey = "hotkey"
    case menuBar = "menubar"
    case settings = "settings"
    case picker = "picker"
    case macro = "macro"
    case compatibility = "compatibility"
    case other = "other"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .typing: return L("Gõ tiếng Việt")
        case .hotkey: return L("Phím tắt")
        case .menuBar: return L("Thanh menu")
        case .settings: return L("Cài đặt")
        case .picker: return "Emoji & GIF"
        case .macro: return L("Gõ tắt")
        case .compatibility: return L("Tương thích ứng dụng")
        case .other: return L("Khác")
        }
    }
}

struct BugReportView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL
    private var bindable: Bindable<AppState> { Bindable(appState) }

    @State private var bugTitle: String = ""
    @State private var bugDescription: String = ""
    @State private var affectedApp: String = ""
    @State private var reproductionSteps: String = ""
    @State private var actualResult: String = ""
    @State private var expectedResult: String = ""
    @State private var contactEmail: String = ""
    @State private var bugSeverity: BugSeverity = .normal
    @State private var bugArea: BugArea = .typing
    @State private var logBuffer: String = ""
    @State private var isLoadingLogs: Bool = false
    @State private var showCopiedAlert: Bool = false
    @State private var showSavedAlert: Bool = false
    @State private var showSaveErrorAlert: Bool = false
    @State private var savedLocation: String = ""
    @State private var saveErrorMessage: String = ""
    // Default: OFF to avoid loading heavy OSLog snapshot when chỉ xem tab
    @State private var showLogPreview: Bool = false
    @State private var showsDetails = false
    @State private var isSending: Bool = false
    @State private var hasLoadedLogsOnce: Bool = false
    @State private var showingSaveReportSheet: Bool = false
    @State private var reportDocument = BugReportDocument(text: "")

    var body: some View {
        SettingsPage {
            problemCard
            attachmentsCard
            sendCard
        }
        .alert(L("Đã sao chép"), isPresented: $showCopiedAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(L("Nội dung báo lỗi đã được sao chép."))
        }
        .alert(L("Đã lưu báo cáo"), isPresented: $showSavedAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(savedLocation.isEmpty ? L("Đã lưu báo cáo.") : L("Đã lưu tại: \(savedLocation)"))
        }
        .alert(L("Không thể lưu báo cáo"), isPresented: $showSaveErrorAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveErrorMessage)
        }
        .fileExporter(
            isPresented: $showingSaveReportSheet,
            document: reportDocument,
            contentType: phtvMarkdownContentType,
            defaultFilename: "phtv-bug-report.md"
        ) { result in
            switch result {
            case .success(let url):
                savedLocation = url.lastPathComponent
                showSavedAlert = true
            case .failure(let error):
                if (error as? CocoaError)?.code == .userCancelled {
                    return
                }
                saveErrorMessage = L("Không thể lưu file: \(error.localizedDescription)")
                showSaveErrorAlert = true
            }
        }
        .onChange(of: appState.includeLogs) { _, newValue in
            if newValue {
                // Load log khi người dùng bật, tránh chiếm RAM nếu không cần
                Task { await loadLogsIfNeeded() }
            } else {
                // Giải phóng bộ nhớ log khi tắt
                logBuffer = ""
                showLogPreview = false
            }
        }
        .onDisappear {
            // Giải phóng log khi rời tab để hạ RAM
            logBuffer = ""
        }
    }

    // MARK: - Form

    private var problemCard: some View {
        SettingsCard {
            VStack(alignment: .leading, spacing: 12) {
                field(L("Tiêu đề")) {
                    TextField(L("Không gõ được tiếng Việt trong Safari"), text: $bugTitle)
                }
                field(L("Mô tả")) {
                    textEditor(
                        $bugDescription, name: L("Mô tả"),
                        placeholder: L("Chuyện gì xảy ra, vào lúc nào?"), minHeight: 70
                    )
                }
                field(L("Ứng dụng hoặc trang web gặp lỗi")) {
                    TextField("Firefox, notion.so", text: $affectedApp)
                }
                Button { showsDetails.toggle() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(showsDetails ? 90 : 0))
                        Text(L("Thêm chi tiết (không bắt buộc)"))
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(showsDetails ? .isSelected : [])
                if showsDetails {
                    details
                }
            }
            .textFieldStyle(.roundedBorder)
            .padding(.vertical, 10)
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            field(L("Các bước tái hiện")) {
                textEditor(
                    $reproductionSteps, name: L("Các bước tái hiện"),
                    placeholder: L("1. Mở… 2. Gõ… 3. Nhấn…"), minHeight: 70
                )
            }
            HStack(alignment: .top, spacing: 10) {
                field(L("Kết quả thực tế")) {
                    textEditor(
                        $actualResult, name: L("Kết quả thực tế"),
                        placeholder: L("Nội dung đang xảy ra"), minHeight: 56
                    )
                }
                field(L("Kết quả mong đợi")) {
                    textEditor(
                        $expectedResult, name: L("Kết quả mong đợi"),
                        placeholder: L("Nội dung đúng mong muốn"), minHeight: 56
                    )
                }
            }
            HStack(alignment: .top, spacing: 10) {
                field(L("Mức độ")) {
                    Picker(L("Mức độ"), selection: $bugSeverity) {
                        ForEach(BugSeverity.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                }
                field(L("Khu vực")) {
                    Picker(L("Khu vực"), selection: $bugArea) {
                        ForEach(BugArea.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                }
                field(L("Email liên hệ")) {
                    // As it is: read as Markdown the address would be drawn as a link.
                    TextField(text: $contactEmail, prompt: Text(verbatim: "ten@example.com")) { Text(L("Email liên hệ")) }
                        .settingsTextField()
                }
            }
        }
    }

    /// The name stays above the field while something is typed into it.
    private func field(_ name: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            content()
                .accessibilityLabel(name)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func textEditor(
        _ text: Binding<String>, name: String, placeholder: String, minHeight: CGFloat
    ) -> some View {
        TextEditor(text: text)
            .font(.body)
            .frame(minHeight: minHeight)
            .settingsTextAreaSurface()
            .overlay(alignment: .topLeading) {
                if text.wrappedValue.isEmpty {
                    Text(placeholder)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .allowsHitTesting(false)
                }
            }
    }

    // MARK: - Attachments

    private var attachmentsCard: some View {
        SettingsCard(L("Đính kèm")) {
            SettingsToggleRow(
                title: L("Thông tin hệ thống"),
                caption: L("Phiên bản PHTV, macOS, chip và bàn phím"),
                isOn: bindable.includeSystemInfo
            )
            SettingsDivider()
            SettingsToggleRow(
                title: L("Báo cáo khi PHTV bị thoát đột ngột"),
                caption: L("Trong 7 ngày gần đây"),
                isOn: bindable.includeCrashLogs
            )
            SettingsDivider()
            SettingsToggleRow(
                title: L("Nhật ký hoạt động"),
                caption: L("Trong 60 phút gần đây"),
                isOn: bindable.includeLogs
            )
            if appState.includeLogs {
                SettingsDivider()
                logRow
            }
        }
    }

    private var logRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if isLoadingLogs {
                    ProgressView().controlSize(.small)
                }
                Text(logStatusText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 10)
                Button(L("Làm mới log")) { Task { await refreshLogs() } }
                    .disabled(isLoadingLogs)
                Button(showLogPreview ? L("Ẩn") : L("Xem")) {
                    showLogPreview.toggle()
                    guard showLogPreview else { return }
                    Task { await loadLogsIfNeeded() }
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if showLogPreview {
                TextEditor(text: .constant(logPreviewText))
                    .font(.system(.caption, design: .monospaced))
                    .frame(minHeight: 140)
                    .roundedTextArea()
                    .disabled(true)
            }
        }
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
    }

    // MARK: - Sending

    private var sendCard: some View {
        SettingsCard(L("Gửi")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Button { Task { await openGitHubIssueAsync() } } label: {
                        Text(L("Gửi qua GitHub")).frame(maxWidth: .infinity)
                    }
                    .adaptiveProminentButtonStyle()
                    Button { Task { await sendEmailReportAsync() } } label: {
                        Text(L("Gửi qua email")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    Button { Task { await copyBugReportToClipboardAsync() } } label: {
                        Text(L("Sao chép")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .controlSize(.large)

                HStack(spacing: 14) {
                    Button(L("Lưu thành tệp…")) { Task { await saveReportToFileAsync() } }
                    Button(L("Điền mẫu"), action: applyTemplateIfNeeded)
                    Button(L("Xoá hết"), role: .destructive, action: clearForm)
                    Spacer(minLength: 0)
                    if isSending {
                        ProgressView().controlSize(.small)
                        Text(L("Đang chuẩn bị báo cáo..."))
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.link)
                .font(.callout)
            }
            .disabled(isSending)
            .padding(.vertical, 10)
        }
    }

    private var logStatusText: String {
        if isLoadingLogs {
            return L("Đang tải log...")
        }
        return hasLoadedLogsOnce ? L("Đã tải log") : L("Sẵn sàng tải log")
    }

    // MARK: - Helper Functions
    private func getChipInfo() -> String {
        var size = 0
        sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
        var machine = [CChar](repeating: 0, count: size)
        sysctlbyname("machdep.cpu.brand_string", &machine, &size, nil, 0)

        // Convert to String properly
        let cpuBrand: String
        if let nullIndex = machine.firstIndex(of: 0) {
            cpuBrand = String(decoding: machine[..<nullIndex].map { UInt8(bitPattern: $0) }, as: UTF8.self)
        } else {
            cpuBrand = String(decoding: machine.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        }

        if cpuBrand.isEmpty {
            // Fallback for Apple Silicon
            #if arch(arm64)
            return "Apple Silicon"
            #else
            return "Intel"
            #endif
        }
        return cpuBrand.trimmingCharacters(in: .whitespaces)
    }

    private func getCurrentKeyboardLayout() -> String {
        guard let inputSource = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let localizedName = TISGetInputSourceProperty(inputSource, kTISPropertyLocalizedName) else {
            return "Unknown"
        }
        let name = Unmanaged<CFString>.fromOpaque(localizedName).takeUnretainedValue() as String
        return "\(name) (\(inputSource.phtvDescriptor?.identifier ?? "?"))"
    }

    // MARK: - Runtime Info Helpers

    private func checkEventTapStatus() -> String {
        switch appState.typingRuntimeHealth.phase {
        case .ready:
            return "✅ Running"
        case .relaunchPending:
            return "🔄 Relaunch pending after permission grant"
        case .waitingForEventTap:
            return "⚠️ Permission OK, tap not initialized"
        case .accessibilityRequired:
            return "❌ No typing permission"
        }
    }

    private func getFrontAppInfo() -> String {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            return "Unknown"
        }

        let appName = frontApp.localizedName ?? "Unknown"
        let bundleId = frontApp.bundleIdentifier ?? "Unknown"

        let englishRule = appState.excludedApps.first { $0.bundleIdentifier == bundleId }
        let alwaysEnglishMark: String
        switch englishRule?.englishBehavior {
        case .switchToEnglish: alwaysEnglishMark = " →E"
        case .lockEnglish: alwaysEnglishMark = " 🔒E"
        case nil: alwaysEnglishMark = ""
        }

        return "\(appName) (\(bundleId))\(alwaysEnglishMark)"
    }

    /// The last Secure Input changes with times, so a report shows who held it and for how long.
    private func typingContextSection() -> String {
        let lines = PHTVTypingContextDiagnostics.shared.historyLines()
        guard !lines.isEmpty else { return "" }
        return "\n## ⌨️ Gõ trong ứng dụng nào (gần đây)\n```\n" + lines.joined(separator: "\n") + "\n```\n"
    }

    private func secureInputHistorySection() -> String {
        let lines = PHTVSecureInputMonitor.shared.historyLines()
        guard !lines.isEmpty else { return "" }
        return "\n## 🔒 Secure Input gần đây\n```\n" + lines.joined(separator: "\n") + "\n```\n"
    }

    private func getExcludedAppsDetails() -> String {
        guard !appState.excludedApps.isEmpty else {
            return ""
        }

        var details = "\n  **Danh sách:**\n"
        for app in appState.excludedApps.prefix(10) {
            details += "  - \(app.name) (\(app.bundleIdentifier)) — \(app.englishBehavior.displayName)\n"
        }

        if appState.excludedApps.count > 10 {
            details += "  - ... và \(appState.excludedApps.count - 10) app khác\n"
        }

        return details
    }

    private func getPerformanceInfo() -> String {
        let processInfo = ProcessInfo.processInfo
        let physicalMemory = processInfo.physicalMemory

        // Get process memory usage
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4

        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_,
                         task_flavor_t(MACH_TASK_BASIC_INFO),
                         $0,
                         &count)
            }
        }

        let usedMemoryMB: Double
        if kerr == KERN_SUCCESS {
            usedMemoryMB = Double(info.resident_size) / 1024.0 / 1024.0
        } else {
            usedMemoryMB = 0
        }

        let totalMemoryGB = Double(physicalMemory) / 1024.0 / 1024.0 / 1024.0

        var output = ""
        output += "- **Memory Usage:** \(String(format: "%.1f MB", usedMemoryMB))\n"
        output += "- **Total RAM:** \(String(format: "%.1f GB", totalMemoryGB))\n"
        output += "- **Uptime:** \(formatUptime(processInfo.systemUptime))"

        return output
    }

    private func formatUptime(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private func getBrowserDetectionInfo() -> String {
        var output = ""

        // Supported browsers
        let supportedBrowsers = [
            "Safari", "Chrome", "Firefox", "Edge", "Arc", "Brave",
            "Vivaldi", "Opera", "Chromium", "Cốc Cốc", "DuckDuckGo",
            "Orion", "Zen", "Dia"
        ]
        output += "- **Supported Browsers:** \(supportedBrowsers.joined(separator: ", "))\n"

        // Browser fix features
        output += "- **Browser Detection & Handling:**\n"
        output += "  - Detection method: ✅ Bundle ID matching (_browserAppSet)\n"
        output += "  - Event posting: ✅ CGEventTapPostEvent (standard)\n"
        output += "  - HID tap/AX API: ❌ Disabled for browsers (autocomplete incompatible)\n"
        output += "  - Backspace method: ✅ Standard SendBackspace() - no delays\n"
        output += "  - Address bar fix: ✅ Prevents Spotlight-style handling on browser\n"
        output += "  - Empty char timing: ✅ Smart detection (skips '/' shortcuts)\n"
        output += "  - Step-by-step mode: \(appState.sendKeyStepByStep ? "✅ Enabled (global)" : "❌ Disabled (default)")\n"
        output += "  - Auto word restore: \(appState.autoRestoreEnglishWord ? "✅ (\(appState.autoRestoreEnglishWordMode.reportLabel))" : "❌")\n"

        // Current front app
        output += "- **Current App:** \(getFrontAppInfo())\n"

        // Terminal/IDE detection
        output += "- **Terminal/IDE Apps:** Auto-detected via bundle ID (iTerm2, Terminal, VS Code, etc.)\n"
        output += "- **Spotlight-like Apps:** Auto-detected via AX API + bundle ID\n"

        return output
    }

    private func loadDebugLogsAsync() async {
        guard !isLoadingLogs else { return }
        isLoadingLogs = true

        let logs = await BugReportLogCollector.fetchLogsInBackground(maxEntries: 80)

        logBuffer = logs
        isLoadingLogs = false
        hasLoadedLogsOnce = true
    }

    private func loadLogsIfNeeded() async {
        if logBuffer.isEmpty {
            await loadDebugLogsAsync()
        }
    }

    private func refreshLogs() async {
        logBuffer = ""
        await loadDebugLogsAsync()
    }

    /// Tạo báo lỗi với logs đã được fetch sẵn (không block main thread)
    private func generateBugReportWithLogs(_ logs: String, crashLogs: String) -> String {
        var report = """
        # Báo lỗi PHTV

        ## 📋 Tiêu đề
        \(bugTitle.isEmpty ? "(Chưa nhập)" : bugTitle)

        ## 🧭 Phân loại
        - **Mức độ:** \(bugSeverity.badge) \(bugSeverity.displayName)
        - **Khu vực:** \(bugArea.displayName)
        \(contactEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "" : "- **Liên hệ:** \(contactEmail)")

        ## 📝 Mô tả chi tiết
        \(bugDescription.isEmpty ? "(Chưa nhập)" : bugDescription)

        ## 🎯 Phạm vi xảy ra
        - **Ứng dụng/trang web:** \(affectedApp.isEmpty ? "(Chưa nhập)" : affectedApp)

        ## 🔁 Các bước tái hiện
        \(reproductionSteps.isEmpty ? "(Chưa nhập)" : reproductionSteps)

        ## ❌ Kết quả thực tế
        \(actualResult.isEmpty ? "(Chưa nhập)" : actualResult)

        ## ✅ Kết quả mong đợi
        \(expectedResult.isEmpty ? "(Chưa nhập)" : expectedResult)

        """

        if appState.includeSystemInfo {
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "N/A"
            let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "N/A"
            let macOS = ProcessInfo.processInfo.operatingSystemVersionString

            report += """
            ## 💻 Thông tin hệ thống
            - **Phiên bản PHTV:** \(version) (build \(build))
            - **macOS:** \(macOS)
            - **Chip:** \(getChipInfo())
            - **Bàn phím:** \(getCurrentKeyboardLayout())
            - **Bộ gõ tiếng Việt khác trong macOS:** \(PHTVVietnameseInputMethodGuard.shared.reportDescription)
            - **Nhờ bộ gõ của macOS:** \(PHTVStandInTypist.shared.reportDescription)

            ## ⚙️ Cài đặt hiện tại
            - **Chế độ:** \(appState.isEnabled ? "🇻🇳 Tiếng Việt" : "🇬🇧 English")
            - **Kiểu gõ:** \(appState.inputMethod.rawValue)
            - **Bảng mã:** \(appState.codeTable.rawValue)
            - **Kiểm tra chính tả:** \(appState.checkSpelling ? "✅" : "❌")
            - **Gõ tắt (Macro):** \(appState.useMacro ? "✅" : "❌")
            - **Macro in English mode:** \(appState.useMacroInEnglishMode ? "✅" : "❌")
            - **Text Replacements của macOS:** \(appState.useSystemTextReplacements ? "✅" : "❌")
            - **Smart switch:** \(appState.useSmartSwitchKey ? "✅" : "❌")
            - **Modern orthography:** \(appState.useModernOrthography ? "✅" : "❌")
            - **Quick Telex:** \(appState.quickTelex ? "✅" : "❌")
            - **Phụ âm tùy chỉnh:** \(appState.allowConsonantZFWJ ? "✅" : "❌")
            - **Quick Start Consonant:** \(appState.quickStartConsonant ? "✅" : "❌")
            - **Quick End Consonant:** \(appState.quickEndConsonant ? "✅" : "❌")
            - **Beep on mode switch:** \(appState.beepOnModeSwitch ? "✅" : "❌")
            - **Vietnamese menubar icon:** \(appState.useVietnameseMenubarIcon ? "✅" : "❌")
            - **Show icon on Dock:** \(appState.showIconOnDock ? "✅" : "❌")

            ## 🔐 Quyền & Trạng thái
            - **Runtime Session:** \(PHTVLogger.shared.currentSessionID())
            - **Runtime Phase:** \(appState.typingRuntimeHealth.phase.rawValue)
            - **Typing Permission:** \(PHTVTypingPermission.reportDescription)
            - **Event Tap:** \(checkEventTapStatus())
            - **Event Tap Recovery:** \(PHTVEventTapService.diagnosticSnapshot().reportDescription)
            - **Slow keystrokes:** \(PHTVCallbackLatencyMonitor.snapshot().reportDescription)
            - **Secure Input:** \(PHTVSecureInputMonitor.shared.reportDescription())
            - **Active App Profile:** \(appState.typingRuntimeHealth.activeAppProfile.displayName)
            - **Active Bundle ID:** \(appState.typingRuntimeHealth.activeBundleId ?? "Unknown")
            - **Binary Architecture:** \(PHTVManager.getBinaryArchitectures())
            - **Binary Integrity:** \(PHTVManager.checkBinaryIntegrity() ? "✅ Intact" : "⚠️ Modified (CleanMyMac?)")
            - **Front App:** \(getFrontAppInfo())
            - **English App Rules:** \(appState.excludedApps.isEmpty ? "Không có" : "\(appState.excludedApps.count) app(s)")
            - **Menu Bar Recovery:** \(StatusBarMenuManager.shared.diagnosticState)
            \(getExcludedAppsDetails())
            \(secureInputHistorySection())
            \(typingContextSection())
            ## 🔧 Advanced Settings
            - **Layout Compat:** \(appState.performLayoutCompat ? "✅" : "❌")
            - **Send key step by step:** \(appState.sendKeyStepByStep ? "✅" : "❌")
            - **Auto restore word:** \(appState.autoRestoreEnglishWord ? "✅ (\(appState.autoRestoreEnglishWordMode.reportLabel))" : "❌")
            - **Restore on Escape:** \(appState.restoreOnEscape ? "✅" : "❌")
            - **Pause key enabled:** \(appState.pauseKeyEnabled ? "✅" : "❌")

            ## 📊 Hiệu năng
            \(getPerformanceInfo())

            ## 🌐 Browser & App Detection
            \(getBrowserDetectionInfo())

            """

        }

        // Thêm crash logs nếu có
        if !crashLogs.isEmpty {
            report += """
            ## 💥 Crash Logs gần đây
            ```
            \(crashLogs)
            ```

            """
        }

        if appState.includeLogs {
            // File logs từ PHTVLogger
            let fileLogs = PHTVLogger.shared.getFileLogs()
            if !fileLogs.isEmpty {
                report += """
                ## 📄 File Logs (PHTVLogger)
                ```
                \(String(fileLogs.suffix(2000)))
                ```

                """
            }

            // OSLog
            if !logs.isEmpty {
                report += """
                ## 📊 System Logs (OSLog)
                ```
                \(logs)
                ```
                """
            }
        }

        return report
    }

    private func copyBugReportToClipboardAsync() async {
        guard !isSending else { return }
        isSending = true

        async let crashLogs = BugReportCrashLogCollector.recentCrashLogsInBackground(
            includeCrashLogs: appState.includeCrashLogs,
            detail: .full
        )

        // Lấy FULL logs cho clipboard (đầy đủ nhất)
        let logs: String
        if appState.includeLogs {
            logs = await BugReportLogCollector.fetchLogsInBackground(maxEntries: 120)
            logBuffer = logs
        } else {
            logs = ""
        }

        let report = generateBugReportWithLogs(logs, crashLogs: await crashLogs)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)

        isSending = false
        showCopiedAlert = true
    }

    private func openGitHubIssueAsync() async {
        guard !isSending else { return }
        isSending = true

        async let crashLogs = BugReportCrashLogCollector.recentCrashLogsInBackground(
            includeCrashLogs: appState.includeCrashLogs,
            detail: .compact
        )

        // Lấy log quan trọng
        let importantLogs: String
        if appState.includeLogs {
            importantLogs = await BugReportLogCollector.fetchImportantLogsInBackground()
        } else {
            importantLogs = ""
        }

        // Tạo body cho GitHub URL
        let body = generateCompactReport(withLogs: importantLogs, crashLogs: await crashLogs)

        var components = URLComponents(string: "https://github.com/phamhungtien/PHTV/issues/new")
        components?.queryItems = [
            URLQueryItem(name: "title", value: bugTitle),
            URLQueryItem(name: "body", value: body)
        ]
        if let url = components?.url {
            openExternalURL(url)
        }

        isSending = false
    }

    /// Tạo báo lỗi ngắn gọn để gửi trực tiếp qua URL (không cần paste)
    private func generateCompactReport(withLogs logs: String = "", crashLogs: String = "") -> String {
        var report = ""

        // Mô tả
        if !bugDescription.isEmpty {
            report += "## 📝 Mô tả\n\(bugDescription)\n\n"
        }

        if !affectedApp.isEmpty {
            report += "- **Ứng dụng/trang web:** \(affectedApp)\n\n"
        }

        if !reproductionSteps.isEmpty {
            report += "## 🔁 Các bước tái hiện\n\(reproductionSteps)\n\n"
        }

        if !actualResult.isEmpty || !expectedResult.isEmpty {
            report += "## 🎯 Kết quả\n"
            report += "- **Thực tế:** \(actualResult.isEmpty ? "(Chưa nhập)" : actualResult)\n"
            report += "- **Mong đợi:** \(expectedResult.isEmpty ? "(Chưa nhập)" : expectedResult)\n\n"
        }

        report += "## 🧭 Phân loại\n"
        report += "- **Mức độ:** \(bugSeverity.badge) \(bugSeverity.displayName)\n"
        report += "- **Khu vực:** \(bugArea.displayName)\n"
        if !contactEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            report += "- **Liên hệ:** \(contactEmail)\n"
        }
        report += "\n"

        // Thông tin hệ thống (rút gọn nhưng đầy đủ)
        if appState.includeSystemInfo {
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
            let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
            let macOS = ProcessInfo.processInfo.operatingSystemVersionString
            let chip = getChipInfo()
            let activeBundleId = appState.typingRuntimeHealth.activeBundleId ?? "Unknown"

            report += "## 💻 Hệ thống\n"
            report += "- **PHTV:** \(version) (\(build))\n"
            report += "- **Runtime Session:** \(PHTVLogger.shared.currentSessionID())\n"
            report += "- **Runtime Phase:** \(appState.typingRuntimeHealth.phase.rawValue)\n"
            report += "- **App Profile:** \(appState.typingRuntimeHealth.activeAppProfile.displayName)\n"
            report += "- **Active Bundle ID:** \(activeBundleId)\n"
            report += "- **macOS:** \(macOS)\n"
            report += "- **Chip:** \(chip)\n"
            report += "- **Chế độ:** \(appState.isEnabled ? "🇻🇳 Tiếng Việt" : "🇬🇧 English")\n"
            report += "- **Kiểu gõ:** \(appState.inputMethod.rawValue)\n"
            report += "- **Bảng mã:** \(appState.codeTable.rawValue)\n"
            report += "- **Bàn phím:** \(getCurrentKeyboardLayout())\n"
            report += "- **Bộ gõ tiếng Việt khác trong macOS:** \(PHTVVietnameseInputMethodGuard.shared.reportDescription)\n"
            report += "- **Nhờ bộ gõ của macOS:** \(PHTVStandInTypist.shared.reportDescription)\n"
            report += "- **Secure Input:** \(PHTVSecureInputMonitor.shared.reportDescription())\n"
            report += "- **Typing:** \(PHTVTypingContextDiagnostics.shared.lastSummary ?? "-")\n"
            report += "- **Event Tap Recovery:** \(PHTVEventTapService.diagnosticSnapshot().reportDescription)\n"
            report += "- **Slow keystrokes:** \(PHTVCallbackLatencyMonitor.snapshot().reportDescription)\n"

            // Thêm thông tin permission nếu không có quyền (quan trọng để debug)
            if !appState.hasAccessibilityPermission {
                report += "- ⚠️ **Typing Permission:** \(PHTVTypingPermission.reportDescription)\n"
            }

            // When and to whom Secure Input changed: tells a stuck holder from a password field.
            let secureInputHistory = PHTVSecureInputMonitor.shared.historyLines(limit: 6)
            if !secureInputHistory.isEmpty {
                report += "\n**🔒 Secure Input gần đây:**\n```\n"
                report += secureInputHistory.joined(separator: "\n")
                report += "\n```\n"
            }

            report += "\n"

            // Thêm các settings bất thường (khác default)
            var unusualSettings: [String] = []
            if !appState.useModernOrthography { unusualSettings.append("Old orthography") }
            if appState.quickTelex { unusualSettings.append("Quick Telex") }
            if appState.sendKeyStepByStep { unusualSettings.append("Send key step-by-step") }
            if !appState.excludedApps.isEmpty {
                unusualSettings.append("\(appState.excludedApps.count) English app rules")
            }

            if !unusualSettings.isEmpty {
                report += "**⚙️ Settings:** " + unusualSettings.joined(separator: ", ") + "\n\n"
            }
        }

        // Log lỗi và cảnh báo quan trọng (rút gọn cho URL)
        if appState.includeLogs && !logs.isEmpty {
            report += "## ⚠️ Lỗi và cảnh báo gần đây\n```\n\(logs)\n```\n\n"
        }

        // Thêm crash logs nếu có (rút gọn cho URL)
        if !crashLogs.isEmpty {
            report += "## 💥 Crash Logs\n```\n\(crashLogs)\n```\n"
        }

        return report
    }

    private func sendEmailReportAsync() async {
        guard !isSending else { return }
        isSending = true
        defer { isSending = false }

        async let crashLogs = BugReportCrashLogCollector.recentCrashLogsInBackground(
            includeCrashLogs: appState.includeCrashLogs,
            detail: .full
        )

        let fullLogs: String
        if appState.includeLogs {
            fullLogs = await BugReportLogCollector.fetchLogsInBackground(maxEntries: 120)
        } else {
            fullLogs = ""
        }

        let fullReport = generateBugReportWithLogs(fullLogs, crashLogs: await crashLogs)

        do {
            let attachmentURL = try writeEmailAttachment(fullReport)
            guard let emailService = NSSharingService(named: .composeEmail) else {
                throw CocoaError(.serviceApplicationNotFound)
            }

            emailService.recipients = ["contact@phamhungtien.com"]
            emailService.subject = "Báo lỗi PHTV: \(bugTitle.isEmpty ? "Không có tiêu đề" : bugTitle)"
            let body = """
            Chào bạn,

            Báo cáo chi tiết và các log đã chọn được đính kèm trong file \(attachmentURL.lastPathComponent).

            Mô tả ngắn:
            \(bugDescription.isEmpty ? "(Chưa nhập)" : bugDescription)
            """
            emailService.perform(withItems: [body, attachmentURL])
        } catch {
            // Preserve the report even when no compatible mail client exists.
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(fullReport, forType: .string)
            saveErrorMessage = L("Không thể mở trình soạn email có file đính kèm: \(error.localizedDescription). Báo cáo đầy đủ đã được sao chép vào clipboard.")
            showSaveErrorAlert = true
        }
    }

    private func writeEmailAttachment(_ report: String) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"

        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("PHTV-BugReports", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        let url = directory.appendingPathComponent(
            "phtv-bug-report-\(formatter.string(from: Date())).md"
        )
        try report.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func saveReportToFileAsync() async {
        guard !isSending else { return }
        isSending = true

        async let crashLogs = BugReportCrashLogCollector.recentCrashLogsInBackground(
            includeCrashLogs: appState.includeCrashLogs,
            detail: .full
        )

        let logs: String
        if appState.includeLogs {
            logs = await BugReportLogCollector.fetchLogsInBackground(maxEntries: 120)
        } else {
            logs = ""
        }

        let report = generateBugReportWithLogs(logs, crashLogs: await crashLogs)
        reportDocument = BugReportDocument(text: report)
        showingSaveReportSheet = true

        isSending = false
    }

    @MainActor
    private func openExternalURL(_ url: URL) {
        openURL(url)
    }

    private func applyTemplateIfNeeded() {
        showsDetails = true
        if bugDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            bugDescription = L("Mô tả ngắn gọn vấn đề và thời điểm xảy ra.")
        }
        if reproductionSteps.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            reproductionSteps = L("1. Mở ứng dụng hoặc trang web\n2. Thực hiện thao tác\n3. Quan sát lỗi")
        }
    }

    private func clearForm() {
        bugTitle = ""
        bugDescription = ""
        affectedApp = ""
        reproductionSteps = ""
        actualResult = ""
        expectedResult = ""
        contactEmail = ""
        bugSeverity = .normal
        bugArea = .typing
    }

    private var logPreviewText: String {
        if logBuffer.isEmpty {
            return L("Chưa có log để xem trước.")
        }
        let lines = logBuffer.split(separator: "\n", omittingEmptySubsequences: false)
        let tail = lines.suffix(80)
        return tail.joined(separator: "\n")
    }
}

#Preview {
    BugReportView()
        .environment(AppState.shared)
        .frame(width: 600, height: 800)
}

private extension View {
    @ViewBuilder
    func settingsTextAreaSurface() -> some View {
        if #available(macOS 13.0, *) {
            self
                .scrollContentBackground(.hidden)
                .padding(4)
                .background {
                    PHTVRoundedRect(cornerRadius: 8)
                        .fill(Color(NSColor.textBackgroundColor).opacity(0.72))
                }
                .overlay {
                    PHTVRoundedRect(cornerRadius: 8)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                }
        } else {
            self
                .padding(4)
                .background {
                    PHTVRoundedRect(cornerRadius: 8)
                        .fill(Color(NSColor.textBackgroundColor))
                }
        }
    }
}
