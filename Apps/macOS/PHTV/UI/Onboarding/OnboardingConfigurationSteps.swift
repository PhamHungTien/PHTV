import SwiftUI

struct InputMethodStepView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var settings = appState
        VStack(spacing: 16) {
            OnboardingStepHeader(
                title: L("Chọn kiểu gõ"),
                subtitle: L("Chọn cách gõ bạn quen dùng."),
                icon: "keyboard"
            )
            Form {
                Section(L("Phương pháp gõ")) {
                    Picker(L("Phương pháp gõ"), selection: $settings.inputMethod) {
                        ForEach(InputMethod.allCases) { method in
                            Text(method.displayName).tag(method)
                        }
                    }
                    .pickerStyle(.radioGroup)
                    .labelsHidden()
                    .accessibilityLabel(L("Phương pháp gõ"))
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
    }
}

struct BasicFeaturesStepView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var settings = appState
        VStack(spacing: 16) {
            OnboardingStepHeader(
                title: L("Tuỳ chỉnh cách gõ"),
                subtitle: L("Bạn có thể thay đổi các lựa chọn này trong Cài đặt."),
                icon: "slider.horizontal.3"
            )
            Form {
                Section {
                    Toggle(L("Gõ tắt"), isOn: $settings.useMacro)
                    Toggle(L("Ghi nhớ chế độ theo ứng dụng"), isOn: $settings.useSmartSwitchKey)
                    Toggle(L("Chính tả mới (oà, uý)"), isOn: $settings.useModernOrthography)
                    Toggle(L("Viết hoa đầu câu"), isOn: $settings.upperCaseFirstChar)
                    Toggle(L("Gõ nhanh Telex"), isOn: $settings.quickTelex)
                    Toggle(L("Tự động khôi phục từ"), isOn: $settings.autoRestoreEnglishWord)
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
        }
    }
}
