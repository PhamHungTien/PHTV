//
//  ConvertToolView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import SwiftUI

/// Các bảng mã tiếng Việt hỗ trợ chuyển đổi
enum ConvertCodeTable: Int, CaseIterable, Identifiable {
    case unicode = 0
    case tcvn3 = 1
    case vniWindows = 2
    case unicodeCompound = 3
    case cp1258 = 4

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .unicode: return "Unicode"
        case .tcvn3: return "TCVN3 (ABC)"
        case .vniWindows: return "VNI Windows"
        case .unicodeCompound: return L("Unicode tổ hợp")
        case .cp1258: return "CP 1258"
        }
    }

    var shortName: String {
        switch self {
        case .unicode: return "Unicode"
        case .tcvn3: return "TCVN3"
        case .vniWindows: return "VNI"
        case .unicodeCompound: return L("Tổ hợp")
        case .cp1258: return "CP1258"
        }
    }
}

/// Where the text comes from.
enum ConvertInputMode: String, CaseIterable, Identifiable {
    case manual = "Chuyển văn bản"
    case clipboard = "Chuyển Clipboard"

    var id: String { rawValue }
    var title: String { L(key: rawValue) }
}

/// Turns old documents into text that every app can read, and back.
struct ConvertToolView: View {
    @SceneStorage("ConvertToolInputMode") private var mode = ConvertInputMode.manual
    // PHTVConvertToolTextConversionService reads the same stored choices.
    @AppStorage(UserDefaultsKey.convertToolFromCode) private var storedSource = Defaults.convertToolFromCode
    @AppStorage(UserDefaultsKey.convertToolToCode) private var storedTarget = Defaults.convertToolToCode
    @AppStorage("convertToolToAllCaps") private var toAllCaps = false
    @AppStorage("convertToolToAllNonCaps") private var toAllNonCaps = false
    @AppStorage("convertToolToCapsFirstLetter") private var toCapsFirstLetter = false
    @AppStorage("convertToolToCapsEachWord") private var toCapsEachWord = false
    @AppStorage("convertToolRemoveMark") private var removeMark = false
    @AppStorage("convertToolLiveConvert") private var convertsWhileTyping = true

    @State private var text = ""
    @State private var clipboard = ""
    /// The clipboard holds the result now; converting it once more would spoil it.
    @State private var isClipboardConverted = false
    @State private var result = ""
    /// The answer to "Tự nhận diện", for as long as the text stays the same.
    @State private var detected: (text: String, table: ConvertCodeTable?)?
    @State private var message: Message?

    private struct Message: Equatable {
        let text: String
        var isWarning = false
    }

    private enum LetterCase: String, CaseIterable, Identifiable {
        case none = "Giữ nguyên"
        case allCaps = "CHỮ HOA"
        case allNonCaps = "chữ thường"
        case capsFirstLetter = "Hoa đầu câu"
        case capsEachWord = "Hoa mỗi từ"

        var id: String { rawValue }
        var title: String { L(key: rawValue) }
    }

    private var letterCase: Binding<LetterCase> {
        Binding {
            if toAllCaps { return .allCaps }
            if toAllNonCaps { return .allNonCaps }
            if toCapsFirstLetter { return .capsFirstLetter }
            if toCapsEachWord { return .capsEachWord }
            return .none
        } set: { choice in
            toAllCaps = choice == .allCaps
            toAllNonCaps = choice == .allNonCaps
            toCapsFirstLetter = choice == .capsFirstLetter
            toCapsEachWord = choice == .capsEachWord
        }
    }

    private var source: ConvertCodeTable {
        get { ConvertCodeTable(rawValue: storedSource) ?? .tcvn3 }
        nonmutating set { storedSource = newValue.rawValue }
    }

    private var target: ConvertCodeTable {
        get { ConvertCodeTable(rawValue: storedTarget) ?? .unicode }
        nonmutating set { storedTarget = newValue.rawValue }
    }

    private var input: String { mode == .clipboard ? clipboard : text }

    /// With the same encoding on both sides there are still the capitals and the marks to change.
    private var changesText: Bool { source != target || letterCase.wrappedValue != .none || removeMark }

    /// Everything the result depends on.
    private var choices: [String] {
        [mode.rawValue, "\(storedSource)", "\(storedTarget)", letterCase.wrappedValue.rawValue, "\(removeMark)"]
    }

    var body: some View {
        VStack(spacing: 14) {
            Picker("", selection: $mode) {
                ForEach(ConvertInputMode.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            choicesCard

            HStack(spacing: 14) {
                sourcePane
                resultPane
            }

            footer
        }
        .padding(SettingsLayout.contentPadding)
        .frame(maxWidth: 960)
        // Without a minimum of its own the page would ask for the height it has
        // when it is as narrow as can be, and the window would grow to it.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
        .onChange(of: choices) {
            isClipboardConverted = false
            readClipboard()
            convertWhileTyping()
        }
        .onChange(of: text) { convertWhileTyping() }
        .onChange(of: convertsWhileTyping) { convertWhileTyping() }
        .task {
            readClipboard()
            // Something may have been copied while another app was in front.
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
                readClipboard()
            }
        }
    }

    // MARK: - Choices

    private var choicesCard: some View {
        SettingsCard {
            SettingsFlowLayout(spacing: 10) {
                labeled(L("Từ")) {
                    tablePicker(L("Từ bảng mã"), selection: Binding(get: { source }, set: { source = $0 }))
                }
                Button {
                    (source, target) = (target, source)
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                }
                .buttonStyle(.borderless)
                .help(L("Đổi chiều chuyển mã"))
                .accessibilityLabel(L("Đổi chiều chuyển mã"))
                labeled(L("Sang")) {
                    tablePicker(L("Sang bảng mã"), selection: Binding(get: { target }, set: { target = $0 }))
                }
                Button(L("Tự nhận diện")) { detect(isAsked: true) }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(input.isEmpty)
                    .help(L("Đoán bảng mã của văn bản gốc"))
                Menu(L("Chọn nhanh")) {
                    preset(from: .tcvn3, to: .unicode)
                    preset(from: .vniWindows, to: .unicode)
                    preset(from: .unicodeCompound, to: .unicode)
                }
                .controlSize(.small)
                .fixedSize()
            }
            .padding(.vertical, 10)
            SettingsDivider()
            SettingsFlowLayout(spacing: 14) {
                labeled(L("Kiểu chữ")) {
                    Picker(L("Kiểu chữ"), selection: letterCase) {
                        ForEach(LetterCase.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                Toggle(L("Xoá hết dấu"), isOn: $removeMark)
                    .toggleStyle(.checkbox)
                    .help("tiếng Việt → tieng Viet")
                if mode == .manual {
                    Toggle(L("Chuyển ngay khi gõ"), isOn: $convertsWhileTyping)
                        .toggleStyle(.checkbox)
                }
            }
            .controlSize(.small)
            .padding(.vertical, 10)
        }
        .settingsName(SettingsTab.convertTool.title)
    }

    private func labeled(_ name: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 6) {
            Text(name)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            content()
        }
    }

    private func tablePicker(_ name: String, selection: Binding<ConvertCodeTable>) -> some View {
        Picker(name, selection: selection) {
            ForEach(ConvertCodeTable.allCases) { Text($0.displayName).tag($0) }
        }
        .labelsHidden()
        .controlSize(.small)
        .fixedSize()
    }

    private func preset(from newSource: ConvertCodeTable, to newTarget: ConvertCodeTable) -> some View {
        Button("\(newSource.shortName) → \(newTarget.shortName)") {
            (source, target) = (newSource, newTarget)
        }
    }

    // MARK: - Text

    private var sourcePane: some View {
        pane(L("Văn bản gốc"), text: mode == .clipboard ? .constant(clipboard) : $text, placeholder: mode == .clipboard
            ? L("Không có dữ liệu văn bản. Hãy sao chép văn bản cần chuyển mã trước.") : L("Nhập hoặc dán văn bản")) {
            if mode == .clipboard {
                iconButton("arrow.clockwise", name: L("Làm mới"), action: readClipboard)
            } else {
                iconButton("doc.on.clipboard", name: L("Dán từ clipboard")) {
                    text = NSPasteboard.general.string(forType: .string) ?? ""
                    detect(isAsked: false)
                }
                iconButton("trash", name: L("Xóa văn bản")) { text = "" }
                    .disabled(text.isEmpty)
            }
        }
    }

    private var resultPane: some View {
        pane(L("Kết quả"), text: .constant(result), placeholder: "") {
            iconButton("doc.on.doc", name: L("Sao chép")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(result, forType: .string)
                message = Message(text: L("Đã sao chép kết quả"))
            }
            .disabled(result.isEmpty)
        }
    }

    private func iconButton(_ icon: String, name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon) }
            .buttonStyle(.borderless)
            .help(name)
            .accessibilityLabel(name)
    }

    private func pane(
        _ title: String, text: Binding<String>, placeholder: String, @ViewBuilder buttons: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.headline)
                Spacer(minLength: 0)
                if !text.wrappedValue.isEmpty {
                    Text(L("\(text.wrappedValue.count) ký tự"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                buttons()
            }
            TextEditor(text: text)
                .font(.body)
                .accessibilityLabel(title)
                .scrollContentBackground(.hidden)
                .padding(6)
                .overlay(alignment: .topLeading) {
                    if text.wrappedValue.isEmpty {
                        Text(placeholder)
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .allowsHitTesting(false)
                    }
                }
                .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(.primary.opacity(0.12), lineWidth: 1)
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 12) {
            if let note {
                Text(note.text)
                    .foregroundStyle(note.isWarning ? .orange : .secondary)
            }
            Spacer(minLength: 0)
            if mode == .clipboard {
                Button(L("Chuyển đổi Clipboard"), action: convertClipboard)
                    .adaptiveProminentButtonStyle()
                    .disabled(clipboard.isEmpty || !changesText || isClipboardConverted)
            } else if !convertsWhileTyping {
                Button(L("Chuyển đổi")) { convertInput(tellsResult: true) }
                    .adaptiveProminentButtonStyle()
                    .keyboardShortcut(.return)
                    .disabled(text.isEmpty || !changesText)
            }
        }
        .font(.callout)
        .frame(minHeight: 28)
    }

    private var note: Message? {
        if let message { return message }
        if let detected, detected.text == input {
            switch detected.table {
            case nil: return Message(text: L("Không đoán được: văn bản không có dấu tiếng Việt"), isWarning: true)
            case target: return Message(text: L("Văn bản đã là \(target.displayName)"))
            case source: return Message(text: L("Văn bản gốc là \(source.displayName)"))
            case .some: break // Another one has been chosen since.
            }
        }
        return changesText ? nil : Message(text: L("Hai bảng mã giống nhau, chỉ còn đổi được kiểu chữ và xoá dấu"))
    }

    // MARK: - Converting

    private func readClipboard() {
        guard mode == .clipboard else { return }
        let content = NSPasteboard.general.string(forType: .string) ?? ""
        guard content != clipboard, !(isClipboardConverted && content == result) else { return }
        clipboard = content
        isClipboardConverted = false
        detect(isAsked: false)
        convertInput(tellsResult: false)
    }

    /// Asked for it says what it found, also that it found nothing.
    private func detect(isAsked: Bool) {
        let table = PHTVEncodingDetector.encoding(of: input)
        if let table { source = table }
        detected = isAsked || table == target ? (input, table) : nil
        message = nil
    }

    private func convertWhileTyping() {
        message = nil
        guard mode == .clipboard || convertsWhileTyping else {
            result = ""
            return
        }
        convertInput(tellsResult: false)
    }

    private func convertInput(tellsResult: Bool) {
        guard changesText else {
            result = ""
            return
        }
        // The service reads the stored choices, also if they have never been changed.
        (storedSource, storedTarget) = (source.rawValue, target.rawValue)
        result = PHTVConvertToolTextConversionService.convertText(input)
        guard tellsResult else { return }
        message = result == input
            ? Message(text: L("Văn bản không thay đổi hoặc không chứa ký tự tiếng Việt."), isWarning: true)
            : Message(text: L("Đã chuyển đổi \(input.count) ký tự"))
    }

    /// Through the service, so the formatted copy of the text is converted as well.
    private func convertClipboard() {
        let original = clipboard
        let isDone = PHTVConvertToolTextConversionService.quickConvertClipboard(
            fromCode: Int32(source.rawValue), toCode: Int32(target.rawValue))
        let converted = NSPasteboard.general.string(forType: .string) ?? ""
        guard isDone, converted != original else {
            message = Message(text: L("Không đổi hoặc không chứa ký tự tiếng Việt cần chuyển."), isWarning: true)
            return
        }
        result = converted
        isClipboardConverted = true
        message = Message(text: L("Clipboard đã được chuyển sang \(target.displayName), chỉ cần dán"))
    }
}

#Preview {
    ConvertToolView()
        .frame(width: 640, height: 560)
}
