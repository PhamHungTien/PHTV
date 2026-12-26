//
//  PermissionStepView.swift
//  PHTV
//
//  The setup step where people let PHTV type.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// Shows what is about to happen in System Settings before opening it, so the
/// warning of macOS comes as no surprise. The one button that goes there is
/// the setup's own, at the bottom of the window.
struct PermissionStepView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let guide: PermissionGuideController
    /// Called once when typing becomes possible while this step is visible.
    let onPermissionsReady: (() -> Void)?

    @State private var shownStep: Int
    @State private var isBrowsing = false
    @State private var sawMissingPermission = false
    /// macOS said yes, but no key has shown yet that PHTV really types.
    @State private var isUnconfirmed = false

    private static let sceneWidth: CGFloat = 372
    /// Leaves room for a card below the drawing.
    private static let compactSceneWidth: CGFloat = 296

    init(
        guide: PermissionGuideController = .shared,
        shownStep: Int = 0,
        onPermissionsReady: (() -> Void)? = nil
    ) {
        self.guide = guide
        self.onPermissionsReady = onPermissionsReady
        _shownStep = State(initialValue: shownStep)
    }

    var body: some View {
        let phase: PHTVTypingRuntimePhase = isUnconfirmed ? .waitingForEventTap : appState.typingRuntimeHealth.phase

        VStack(spacing: 16) {
            OnboardingStepHeader(
                title: L("Cho phép PHTV gõ tiếng Việt"),
                subtitle: phase == .accessibilityRequired
                    ? L("macOS cần bạn xác nhận một lần. PHTV sẽ chỉ từng bước ngay cạnh \(guide.labels.settingsApp).")
                    : L("macOS đã cho phép PHTV."),
                icon: "hand.raised.fill"
            )

            Group {
                switch phase {
                case .ready:
                    OnboardingStatusCard(
                        icon: "checkmark.seal.fill",
                        title: L("PHTV đã sẵn sàng"),
                        description: L("Quyền đã được cấp và bộ gõ đã sẵn sàng hoạt động."),
                        tint: .green
                    )
                case .waitingForEventTap:
                    waitingCard(L("Đã có quyền, đang bật bộ gõ…"))
                case .relaunchPending:
                    waitingCard(L("PHTV đang tự mở lại để nhận quyền…"))
                case .accessibilityRequired:
                    guidance
                }
            }
            .padding(.horizontal, OnboardingStyle.contentHorizontalPadding)

            Spacer(minLength: 0)
        }
        .task {
            guide.isSetupOpen = true
            defer { guide.isSetupOpen = false }
            while !Task.isCancelled {
                refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .task(id: autoplayID) {
            await autoplay()
        }
        // Beside System Settings the guide leads; this drawing goes with it.
        .onChange(of: guide.isGuideVisible ? guide.currentStepIndex : nil, initial: true) { _, index in
            if let index { show(index) }
        }
    }

    private var guidance: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 22) {
                PermissionGuideScene(
                    kind: guide.steps[shownStep].kind,
                    labels: guide.labels,
                    appName: guide.appName,
                    width: hasCard ? Self.compactSceneWidth : Self.sceneWidth
                )
                .id(guide.steps[shownStep].kind)
                .transition(.opacity)

                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(guide.steps.enumerated()), id: \.element.id) { index, step in
                        stepRow(index: index, step: step)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if guide.phase == .chosenAppsOnly {
                PermissionGuideChosenAppsView(controller: guide, isWide: true)
                    .padding(14)
                    .background(
                        OnboardingSurface(cornerRadius: 12, fillColor: .orange.opacity(0.1), strokeColor: .orange.opacity(0.3))
                    )
            } else {
                Label {
                    Text(reason)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(.green)
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if guide.hasStarted, guide.canReset, guide.phase == .guiding {
                Button(L("Đã bật mà PHTV vẫn báo thiếu quyền?")) {
                    guide.resetAndStart()
                }
                .buttonStyle(.link)
                .font(.system(size: 11.5))
                .help(L("Xoá quyền cũ của \(guide.appName) trong macOS rồi cấp lại từ đầu."))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Something to do is written below the drawing.
    private var hasCard: Bool { guide.phase == .chosenAppsOnly }

    private var reason: String {
        switch guide.flow {
        case .addWithOverride:
            return L("macOS dùng chung một lời cảnh báo cho mọi công cụ bàn phím. PHTV chỉ dùng quyền này để nhận phím và sửa chữ ở ô bạn đang gõ, xử lý ngay trên máy, không lưu và không gửi phím bạn gõ đi đâu.")
        case .listWithSwitch:
            return L("PHTV chỉ dùng quyền này để nhận phím và sửa chữ ở ô bạn đang gõ, xử lý ngay trên máy, không lưu và không gửi phím bạn gõ đi đâu.")
        }
    }

    private func stepRow(index: Int, step: PermissionGuideStep) -> some View {
        let isShown = index == shownStep
        return Button {
            isBrowsing = true
            show(index)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Text(verbatim: "\(index + 1)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(isShown ? Color.white : Color.secondary)
                    .frame(width: 19, height: 19)
                    .background(Circle().fill(isShown ? Color.orange : Color.primary.opacity(0.1)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(step.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isShown ? Color.primary : Color.secondary)
                    if isShown {
                        Text(step.detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .transition(.opacity)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(PHTVRoundedRect(cornerRadius: 10).fill(Color.primary.opacity(isShown ? 0.06 : 0)))
            .contentShape(PHTVRoundedRect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Bước \(index + 1): \(step.title)"))
        .accessibilityValue(step.detail)
        .accessibilityAddTraits(isShown ? [.isButton, .isSelected] : .isButton)
    }

    private func waitingCard(_ text: String) -> some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text(text).font(.system(size: 13, weight: .medium))
            Spacer()
        }
        .padding(14)
        .background(
            OnboardingSurface(
                cornerRadius: 12,
                fillColor: Color(nsColor: .controlBackgroundColor),
                strokeColor: Color.primary.opacity(0.1)
            )
        )
    }

    private func show(_ index: Int) {
        guard index != shownStep, guide.steps.indices.contains(index) else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
            shownStep = index
        }
    }

    // MARK: - Going through the steps

    /// Plays the steps one after another until the person picks one or goes
    /// to System Settings.
    private var autoplayID: String {
        "\(reduceMotion)-\(isBrowsing)-\(guide.isGuideVisible)"
    }

    private func autoplay() async {
        guard !reduceMotion, !isBrowsing, !guide.isGuideVisible else { return }
        while !Task.isCancelled {
            let beats = PermissionGuideScene.beats(for: guide.steps[shownStep].kind)
            let seconds = beats.reduce(0) { $0 + $1.seconds } + 0.6
            try? await Task.sleep(for: .seconds(max(seconds, 3)))
            guard !Task.isCancelled else { return }
            show((shownStep + 1) % guide.steps.count)
        }
    }

    private func refresh() {
        guide.refreshPhase()
        let state = appState.checkAccessibilityPermission()
        isUnconfirmed = PHTVTypingPermission.grant() == .unconfirmed
        if state != .ready || isUnconfirmed {
            sawMissingPermission = true
            // Permission is there but the tap is not: try again.
            AppDelegate.current()?.continuePermissionGuidanceIfNeeded()
        } else if sawMissingPermission {
            sawMissingPermission = false
            onPermissionsReady?()
        }
    }
}
