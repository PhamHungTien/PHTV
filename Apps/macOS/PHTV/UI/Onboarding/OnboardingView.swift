//
//  OnboardingView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI
import Observation

enum OnboardingStyle {
    static let cardWidth: CGFloat = 740
    static let cardHeight: CGFloat = 560
    static let contentHorizontalPadding: CGFloat = 36
}

/// The first-run setup, kept short as the Human Interface Guidelines ask:
/// only what PHTV needs before it can type, a chance to try it, and an
/// optional fix for macOS text features that fight it. Everything else has
/// sensible defaults in Settings.
enum OnboardingStep: Int, CaseIterable, Identifiable, Sendable {
    case welcome
    case permission
    case typing
    case macTextSettings
    case done

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .welcome: return L("Chào mừng")
        case .permission: return L("Quyền nhập liệu")
        case .typing: return L("Kiểu gõ")
        case .macTextSettings: return L("Tự động sửa của macOS")
        case .done: return L("Hoàn tất")
        }
    }
}

struct OnboardingView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onDismiss: () -> Void
    @AppStorage(UserDefaultsKey.onboardingCompleted) private var hasCompletedOnboarding = false
    @State private var steps: [OnboardingStep]
    @State private var current: OnboardingStep

    /// The permission step: permission guidance opens the setup here so
    /// people who lost the permission don't click through everything again.
    static let permissionStepIndex = OnboardingStep.permission.rawValue

    /// Where an unfinished first-run setup stopped. PHTV relaunches itself
    /// once the permission is granted, so the setup picks up after it.
    static let progressDefaultsKey = "PHTV_OnboardingStep"

    init(onDismiss: @escaping () -> Void, initialStep: Int = 0) {
        self.onDismiss = onDismiss
        let defaults = UserDefaults.standard
        let steps = OnboardingStep.allCases.filter {
            $0 != .macTextSettings || MacTextSubstitutionSettings.current.hasConflicts
        }
        var start = OnboardingStep(rawValue: initialStep) ?? .welcome
        if start == .welcome,
           !defaults.bool(forKey: UserDefaultsKey.onboardingCompleted),
           let saved = (defaults.object(forKey: Self.progressDefaultsKey) as? Int).flatMap(OnboardingStep.init(rawValue:)) {
            start = saved
            if start == .permission, AXIsProcessTrusted() {
                start = .typing
            }
        }
        if !steps.contains(start) {
            start = steps.first { $0.rawValue > start.rawValue } ?? .done
        }
        self._steps = State(initialValue: steps)
        self._current = State(initialValue: start)
    }

    private var position: Int {
        steps.firstIndex(of: current) ?? 0
    }

    private var stepLabel: String {
        L("Bước \(position + 1)/\(steps.count) · \(current.title)")
    }

    private var stepTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(
            insertion: .opacity.combined(with: .offset(x: 24)),
            removal: .opacity.combined(with: .offset(x: -24))
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            ZStack {
                stepContent
                    .id(current)
                    .transition(stepTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 4)
            .padding(.top, 8)
            .padding(.bottom, 12)

            footer
        }
        // The current step lives above this point, so a new language keeps it.
        .phtvLanguageScoped()
        .frame(width: OnboardingStyle.cardWidth, height: OnboardingStyle.cardHeight)
        .onChange(of: current, initial: true) { _, step in
            if !hasCompletedOnboarding {
                UserDefaults.standard.set(step.rawValue, forKey: Self.progressDefaultsKey)
            }
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch current {
        case .welcome:
            WelcomeStepView()
        case .permission:
            AccessibilityStepView(onPermissionsReady: advanceAfterPermissionsGranted)
        case .typing:
            TypingStepView()
        case .macTextSettings:
            MacTextSettingsStepView()
        case .done:
            CompletionStepView()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Text(L("Thiết lập PHTV"))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            VStack(alignment: .trailing, spacing: 5) {
                Text(stepLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                OnboardingProgressBar(currentStep: position, totalSteps: steps.count)
            }

            Button(action: skip) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 16, height: 16)
            }
            .adaptiveBorderedButtonStyle()
            .buttonBorderShape(.circle)
            .keyboardShortcut(.cancelAction)
            .help(L("Đóng thiết lập nhanh"))
            .accessibilityLabel(L("Đóng thiết lập nhanh"))
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Divider()

            HStack {
                if current == .welcome {
                    Button(L("Để sau"), action: skip)
                        .adaptiveBorderedButtonStyle()
                        .help(L("Dùng cài đặt sẵn. Mở lại hướng dẫn này trong Cài đặt › Hệ thống."))
                } else {
                    Button(L("Quay lại"), action: goToPreviousStep)
                        .keyboardShortcut("[", modifiers: .command)
                        .adaptiveBorderedButtonStyle()
                }

                Spacer()

                Button(primaryTitle, action: primaryAction)
                    .adaptiveProminentButtonStyle()
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.horizontal, 18)
            .frame(height: 60)
        }
    }

    private var primaryTitle: String {
        switch current {
        case .welcome: return L("Bắt đầu")
        case .done: return L("Bắt đầu sử dụng")
        default: return L("Tiếp tục")
        }
    }

    private func primaryAction() {
        if current == .done {
            finish()
        } else {
            goToNextStep()
        }
    }

    /// Closing early counts as done, so the setup doesn't come back on every
    /// launch. A missing permission still brings people to its step.
    private func skip() {
        finish()
    }

    private func finish() {
        hasCompletedOnboarding = true
        UserDefaults.standard.removeObject(forKey: Self.progressDefaultsKey)
        onDismiss()
    }

    private func move(to step: OnboardingStep) {
        guard step != current else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .snappy(duration: 0.25)) {
            current = step
        }
    }

    private func goToPreviousStep() {
        guard position > 0 else { return }
        move(to: steps[position - 1])
    }

    private func goToNextStep() {
        guard position + 1 < steps.count else { return }
        move(to: steps[position + 1])
    }

    /// The permission just got granted on its step: let the green
    /// confirmation show for a moment, then move on.
    private func advanceAfterPermissionsGranted() {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            guard current == .permission else { return }
            goToNextStep()
        }
    }
}

// MARK: - Visual Styles

struct OnboardingSurface: View {
    let cornerRadius: CGFloat
    let fillColor: Color
    let strokeColor: Color

    var body: some View {
        PHTVRoundedRect(cornerRadius: cornerRadius, style: .continuous)
            .fill(fillColor)
            .overlay(
                PHTVRoundedRect(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: 0.5)
            )
    }
}

struct OnboardingProgressBar: View {
    let currentStep: Int
    let totalSteps: Int

    var body: some View {
        ProgressView(value: Double(currentStep + 1), total: Double(totalSteps))
            .progressViewStyle(.linear)
            .frame(width: 140)
            .accessibilityLabel(L("Tiến trình thiết lập"))
            .accessibilityValue(L("Bước \(currentStep + 1) trên \(totalSteps)"))
    }

}

struct OnboardingStepHeader: View {
    let title: String
    let subtitle: String
    let icon: String

    var body: some View {
        HStack(spacing: 14) {
            OnboardingIconBadge(symbol: icon)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 20, weight: .bold))
                    .accessibilityAddTraits(.isHeader)

                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
        .padding(.horizontal, OnboardingStyle.contentHorizontalPadding)
        .padding(.top, 6)
    }
}

struct OnboardingIconBadge: View {
    let symbol: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            PHTVRoundedRect(cornerRadius: 10, style: .continuous)
                .fill(Color(NSColor.controlBackgroundColor))
                .overlay(
                    PHTVRoundedRect(cornerRadius: 10, style: .continuous)
                        .stroke(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08), lineWidth: 0.5)
                )
                .frame(width: 40, height: 40)

            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.accentColor)
        }
    }
}

// MARK: - Reusable Components


struct OnboardingStatusCard: View {
    let icon: String
    let title: String
    let description: String
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))

                Text(description)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(14)
        .background(
            OnboardingSurface(
                cornerRadius: 12,
                fillColor: tint.opacity(0.08),
                strokeColor: tint.opacity(0.2)
            )
        )
    }
}

struct OnboardingNumberedRow: View {
    let number: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(number)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.accentColor)
                .frame(width: 16, height: 16)
                .background(
                    Circle()
                        .fill(Color.accentColor.opacity(0.12))
                )

            Text(text)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct OnboardingPermissionStateRow: View {
    let title: String
    let detail: String
    let granted: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: granted ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(granted ? .green : .orange)
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))

                Text(detail)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            OnboardingSurface(
                cornerRadius: 10,
                fillColor: Color(nsColor: .controlBackgroundColor),
                strokeColor: Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08)
            )
        )
    }
}

struct AccessibilityStepView: View {
    @Environment(AppState.self) private var appState
    /// Called once when Accessibility and the active tap become ready while
    /// this step is visible, so onboarding can advance on its own.
    var onPermissionsReady: (() -> Void)? = nil
    @State private var sawMissingPermission = false

    var body: some View {
        let runtimeHealth = appState.typingRuntimeHealth
        let permissionName = PHTVAccessibilityPermissionNaming.displayName

        VStack(spacing: 14) {
            OnboardingStepHeader(
                title: L("Cho phép PHTV nhận phím"),
                subtitle: L("PHTV cần quyền \(permissionName) để thêm dấu vào chữ bạn gõ, trong mọi ứng dụng."),
                icon: "hand.raised.fill"
            )

            VStack(spacing: 12) {
                OnboardingPermissionStateRow(
                    title: permissionName,
                    detail: L("Cho phép PHTV thao tác với ô nhập liệu và xử lý bàn phím."),
                    granted: runtimeHealth.hasAccessibilityPermission
                )

                permissionGuidanceContent(for: runtimeHealth)

                Label(L("Phím bạn gõ chỉ được xử lý trên máy này. PHTV không lưu hay gửi chúng đi đâu."), systemImage: "lock.shield")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let actionTitle = permissionActionTitle(for: runtimeHealth.phase) {
                    Button(actionTitle) {
                        AppDelegate.current()?.continuePermissionGuidanceIfNeeded(
                            forceOpenSystemSettings: true
                        )
                    }
                    .adaptiveProminentButtonStyle()
                    .controlSize(.large)
                }

                if runtimeHealth.phase == .accessibilityRequired {
                    Text(L("Bạn có thể tiếp tục và cấp quyền sau. PHTV sẽ nhắc lại khi cần."))
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, OnboardingStyle.contentHorizontalPadding)

            Spacer()
        }
        .task {
            refreshPermissionState()

            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                refreshPermissionState()
            }
        }
    }

    @ViewBuilder
    private func permissionGuidanceContent(for runtimeHealth: PHTVTypingRuntimeHealthSnapshot) -> some View {
        let permissionName = PHTVAccessibilityPermissionNaming.displayName
        switch runtimeHealth.phase {
        case .ready:
            OnboardingStatusCard(
                icon: "checkmark.seal.fill",
                title: L("PHTV đã sẵn sàng"),
                description: L("Quyền đã được cấp và bộ gõ đã sẵn sàng hoạt động."),
                tint: .green
            )
        case .accessibilityRequired:
            guidancePanel(
                title: L("Cấp quyền \(permissionName)"),
                rows: [
                    L("Nhấn nút bên dưới để PHTV làm mới mục quyền cũ rồi mở Cài đặt Hệ thống."),
                    L("Trong Quyền riêng tư & Bảo mật > \(permissionName), bật PHTV."),
                    L("Sau khi macOS nhận quyền, PHTV sẽ tự khởi tạo bộ gõ.")
                ]
            )
        case .relaunchPending:
            OnboardingStatusCard(
                icon: "arrow.clockwise.circle.fill",
                title: L("PHTV đang tự khởi động lại"),
                description: L("macOS đã nhận quyền. PHTV đang chờ mở lại để bộ gõ hoạt động ổn định."),
                tint: .blue
            )

            guidancePanel(
                title: L("Trong lúc chờ"),
                rows: [
                    L("Giữ nguyên cửa sổ cài đặt trong vài giây để macOS hoàn tất áp dụng quyền."),
                    L("PHTV sẽ tự mở lại. Nếu chưa thấy, hãy mở lại PHTV một lần."),
                    L("Khi PHTV mở lại, trạng thái sẽ tự chuyển sang sẵn sàng.")
                ]
            )
        case .waitingForEventTap:
            OnboardingStatusCard(
                icon: "clock.badge.exclamationmark.fill",
                title: L("Đang hoàn tất khởi tạo"),
                description: L("Quyền đã được cấp, nhưng PHTV vẫn đang chờ bộ gõ hoạt động."),
                tint: .yellow
            )

            guidancePanel(
                title: L("Nếu chưa hoạt động"),
                rows: [
                    L("Nhấn Thử lại ngay để PHTV tự kiểm tra và khởi tạo lại bộ gõ."),
                    L("Nếu vừa cấp quyền, hãy chờ vài giây để macOS áp dụng thay đổi."),
                    L("Nếu vẫn chưa gõ được, hãy đóng rồi mở lại PHTV một lần.")
                ]
            )
        }
    }

    private func guidancePanel(title: String, rows: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                OnboardingNumberedRow(number: "\(index + 1)", text: row)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            OnboardingSurface(
                cornerRadius: 14,
                fillColor: Color(nsColor: .controlBackgroundColor),
                strokeColor: Color.black.opacity(0.1)
            )
        )
    }

    private func permissionActionTitle(for phase: PHTVTypingRuntimePhase) -> String? {
        switch phase {
        case .accessibilityRequired:
            return L("Mở \(PHTVAccessibilityPermissionNaming.displayName)")
        case .waitingForEventTap:
            return L("Thử lại ngay")
        case .ready, .relaunchPending:
            return nil
        }
    }

    private func refreshPermissionState() {
        let permissionState = appState.checkAccessibilityPermission()

        if permissionState != .ready {
            sawMissingPermission = true
            AppDelegate.current()?.continuePermissionGuidanceIfNeeded()
        } else if sawMissingPermission {
            sawMissingPermission = false
            onPermissionsReady?()
        }
    }
}

// MARK: - Onboarding Container

struct OnboardingContainer<Content: View>: View {
    @Binding var showOnboarding: Bool
    var initialStep: Int
    let content: Content

    init(showOnboarding: Binding<Bool>,
         initialStep: Int = 0,
         @ViewBuilder content: () -> Content) {
        self._showOnboarding = showOnboarding
        self.initialStep = initialStep
        self.content = content()
    }

    var body: some View {
        content
            .sheet(isPresented: $showOnboarding) {
                OnboardingView(
                    onDismiss: { showOnboarding = false },
                    initialStep: initialStep
                )
            }
    }
}
