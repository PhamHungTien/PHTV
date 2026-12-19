//
//  OnboardingConfigurationSteps.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import SwiftUI

// MARK: - Welcome

struct WelcomeStepView: View {
    var body: some View {
        let model = PHTVLanguageModel.shared

        VStack(spacing: 18) {
            Spacer(minLength: 0)

            Image(nsImage: NSApp.applicationIconImage ?? NSImage())
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 88, height: 88)
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(L("Chào mừng đến với PHTV"))
                    .font(.system(size: 26, weight: .bold))
                    .accessibilityAddTraits(.isHeader)

                Text(L("Bộ gõ tiếng Việt nhanh và riêng tư cho Mac."))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 10) {
                OnboardingFeatureRow(
                    icon: "keyboard",
                    text: L("Gõ Telex, VNI hoặc Simple Telex trong mọi ứng dụng.")
                )
                OnboardingFeatureRow(
                    icon: "arrow.left.arrow.right",
                    text: L("Đổi Việt/Anh bằng phím tắt hoặc từ thanh menu.")
                )
                OnboardingFeatureRow(
                    icon: "lock.shield",
                    text: L("Phím bạn gõ chỉ được xử lý trên máy này.")
                )
            }
            .frame(maxWidth: 420, alignment: .leading)

            VStack(spacing: 8) {
                // Written in both languages: someone who reads only one of
                // them still finds the switch.
                Text(verbatim: "Ngôn ngữ giao diện · Interface language")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                Picker(selection: Binding(
                    get: { model.language },
                    set: { model.select(.fixed($0)) }
                )) {
                    ForEach(PHTVInterfaceLanguage.allCases) { language in
                        Text(verbatim: language.nativeName).tag(language)
                    }
                } label: {
                    Text(verbatim: "Ngôn ngữ giao diện · Interface language")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            .padding(.top, 4)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, OnboardingStyle.contentHorizontalPadding)
    }
}

struct OnboardingFeatureRow: View {
    let icon: String
    let text: String

    var body: some View {
        Label {
            Text(text)
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 22)
        }
    }
}

// MARK: - Typing

struct TypingStepView: View {
    @Environment(AppState.self) private var appState
    @FocusState private var isTryFieldFocused: Bool
    @State private var sample = ""

    var body: some View {
        @Bindable var settings = appState
        let example = Self.example(for: appState.inputMethod)

        VStack(spacing: 16) {
            OnboardingStepHeader(
                title: L("Chọn kiểu gõ và gõ thử"),
                subtitle: L("Chọn kiểu gõ quen tay, rồi gõ thử ngay bên dưới."),
                icon: "keyboard"
            )

            VStack(alignment: .leading, spacing: 16) {
                Picker(L("Kiểu gõ"), selection: $settings.inputMethod) {
                    ForEach(InputMethod.allCases) { method in
                        Text(method.displayName).tag(method)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 6) {
                    TextField(L("Gõ thử ở đây"), text: $sample)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 17))
                        .focused($isTryFieldFocused)
                        .accessibilityHint(L("Gõ \(example.keys) để được \(example.result)"))

                    Text(L("Ví dụ: gõ \(example.keys) để được \(example.result)"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                VStack(alignment: .leading, spacing: 8) {
                    OnboardingFeatureRow(
                        icon: "arrow.left.arrow.right",
                        text: L("Đổi Việt/Anh: nhấn \(appState.switchHotkeyDisplay), hoặc bấm biểu tượng PHTV trên thanh menu.")
                    )

                    if !appState.isTypingPermissionReady {
                        OnboardingFeatureRow(
                            icon: "exclamationmark.triangle",
                            text: L("Chưa gõ thử được vì PHTV chưa có quyền nhập liệu. Quay lại bước trước để cấp quyền.")
                        )
                    }
                }
            }
            .padding(.horizontal, OnboardingStyle.contentHorizontalPadding)

            Spacer(minLength: 0)
        }
        .defaultFocus($isTryFieldFocused, true)
    }

    /// Keys that type "Tiếng Việt" with each method.
    static func example(for method: InputMethod) -> (keys: String, result: String) {
        switch method {
        case .vni:
            return ("Tie6ng1 Vie6t5", "Tiếng Việt")
        case .telex, .simpleTelex1, .simpleTelex2:
            return ("Tieengs Vieetj", "Tiếng Việt")
        }
    }
}

extension AppState {
    /// The Việt/Anh hotkey as the menu shows it, such as "⌃⇧".
    var switchHotkeyDisplay: String {
        HotkeyFormatter.switchHotkeyString(
            control: switchKeyControl,
            option: switchKeyOption,
            shift: switchKeyShift,
            command: switchKeyCommand,
            fn: switchKeyFn,
            keyCode: switchKeyCode,
            keyName: switchKeyName
        )
    }
}

// MARK: - macOS text features

/// macOS features that rewrite text right after it is typed and so undo
/// what PHTV just wrote. NSSpellChecker reports the settings people choose
/// in System Settings › Keyboard › Input Sources › Edit.
struct MacTextSubstitutionSettings: Equatable {
    struct Item: Identifiable, Equatable {
        let id: String
        let title: String
        let isOn: Bool
    }

    var spellingCorrection: Bool
    var capitalization: Bool
    var periodSubstitution: Bool
    var smartQuotesAndDashes: Bool
    var inlinePrediction: Bool

    @MainActor
    static var current: Self {
        Self(
            spellingCorrection: NSSpellChecker.isAutomaticSpellingCorrectionEnabled,
            capitalization: NSSpellChecker.isAutomaticCapitalizationEnabled,
            periodSubstitution: NSSpellChecker.isAutomaticPeriodSubstitutionEnabled,
            smartQuotesAndDashes: NSSpellChecker.isAutomaticQuoteSubstitutionEnabled
                || NSSpellChecker.isAutomaticDashSubstitutionEnabled,
            inlinePrediction: NSSpellChecker.isAutomaticInlinePredictionEnabled
        )
    }

    var hasConflicts: Bool {
        items.contains(where: \.isOn)
    }

    var items: [Item] {
        [
            Item(id: "spelling", title: L("Tự động sửa lỗi chính tả"), isOn: spellingCorrection),
            Item(id: "capitalization", title: L("Tự động viết hoa từ"), isOn: capitalization),
            Item(id: "prediction", title: L("Hiện văn bản dự đoán ngay trong dòng"), isOn: inlinePrediction),
            Item(id: "period", title: L("Thêm dấu chấm khi nhấn dấu cách hai lần"), isOn: periodSubstitution),
            Item(id: "quotes", title: L("Dùng dấu ngoặc kép và gạch ngang thông minh"), isOn: smartQuotesAndDashes),
        ]
    }
}

struct MacTextSettingsStepView: View {
    @Environment(\.openURL) private var openURL
    @State private var settings = MacTextSubstitutionSettings.current

    var body: some View {
        VStack(spacing: 16) {
            OnboardingStepHeader(
                title: L("Tắt tự động sửa của macOS"),
                subtitle: L("Các mục đang bật có thể sửa đè chữ PHTV vừa gõ. Bước này không bắt buộc."),
                icon: "text.badge.xmark"
            )

            VStack(alignment: .leading, spacing: 12) {
                VStack(spacing: 0) {
                    ForEach(settings.items) { item in
                        HStack(spacing: 10) {
                            Image(systemName: item.isOn ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(item.isOn ? Color.orange : Color.green)
                                .accessibilityHidden(true)
                            Text(item.title)
                                .font(.system(size: 13))
                            Spacer()
                            Text(item.isOn ? L("Đang bật") : L("Đã tắt"))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 7)
                        .accessibilityElement(children: .combine)

                        if item.id != settings.items.last?.id {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    OnboardingSurface(
                        cornerRadius: 12,
                        fillColor: Color(nsColor: .controlBackgroundColor),
                        strokeColor: Color.primary.opacity(0.1)
                    )
                )

                if settings.hasConflicts {
                    HStack(alignment: .firstTextBaseline) {
                        Text(L("Trong Cài đặt hệ thống, mở Bàn phím › Nguồn đầu vào › Sửa…, rồi tắt các mục đang bật."))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Button(L("Mở Cài đặt Bàn phím")) {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
                                openURL(url)
                            }
                        }
                        .adaptiveBorderedButtonStyle()
                    }
                } else {
                    OnboardingStatusCard(
                        icon: "checkmark.seal.fill",
                        title: L("Không còn mục nào xung đột"),
                        description: L("macOS sẽ không sửa đè chữ tiếng Việt bạn gõ."),
                        tint: .green
                    )
                }
            }
            .padding(.horizontal, OnboardingStyle.contentHorizontalPadding)

            Spacer(minLength: 0)
        }
        .task {
            // System Settings changes these while the step is open.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let latest = MacTextSubstitutionSettings.current
                if latest != settings { settings = latest }
            }
        }
    }
}
