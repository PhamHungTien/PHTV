//
//  KeyboardCleaningSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

struct KeyboardCleaningSettingsView: View {
    @Environment(AppState.self) private var appState
    @AppStorage(UserDefaultsKey.keyboardCleaningDuration) private var durationSeconds = Defaults.keyboardCleaningDuration
    @State private var snapshot = PHTVKeyboardCleaningService.snapshot()

    private var canStartCleaning: Bool {
        appState.systemState.isTypingPermissionReady && !snapshot.isActive
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: SettingsLayout.sectionSpacing) {
                cleaningSection
                durationSection
                if !appState.systemState.isTypingPermissionReady {
                    permissionSection
                }

                Spacer(minLength: SettingsLayout.sectionSpacing)
            }
            .settingsPageFrame()
        }
        .settingsBackground()
        .task {
            await refreshCleaningSnapshotLoop()
        }
        .task {
            await observeCleaningStateChanges()
        }
    }

    private var cleaningSection: some View {
        SettingsCard(
            title: L("Lau bàn phím"),
            subtitle: L("Tạm chặn phím khi vệ sinh bàn phím"),
            icon: "keyboard.badge.eye"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(snapshot.isActive ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.12))
                        Image(systemName: snapshot.isActive ? "lock.fill" : "keyboard")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(snapshot.isActive ? Color.accentColor : .secondary)
                    }
                    .frame(width: 72, height: 72)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(snapshot.isActive ? L("Đang chặn bàn phím") : L("Sẵn sàng lau bàn phím"))
                            .font(.title3)
                            .fontWeight(.semibold)

                        Text(statusText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)
                }

                if snapshot.isActive {
                    VStack(alignment: .leading, spacing: 7) {
                        ProgressView(value: snapshot.progress, total: 1)
                            .progressViewStyle(.linear)

                        Text(L("%@ giây còn lại", "\(snapshot.remainingSeconds)"))
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        startCleaning()
                    } label: {
                        Label(L("Bắt đầu"), systemImage: "play.fill")
                    }
                    .adaptiveProminentButtonStyle()
                    .disabled(!canStartCleaning)

                    Button {
                        stopCleaning()
                    } label: {
                        Label(L("Dừng"), systemImage: "stop.fill")
                    }
                    .adaptiveBorderedButtonStyle()
                    .disabled(!snapshot.isActive)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var durationTitle: String {
        switch durationSeconds {
        case 30: return L("30 giây")
        case 60: return L("1 phút")
        case 120: return L("2 phút")
        case 300: return L("5 phút")
        default: return L("%@ giây", "\(Int(durationSeconds))")
        }
    }

    private var durationSection: some View {
        SettingsCard(
            title: L("Thời gian"),
            subtitle: L("Chọn thời lượng chặn phím"),
            icon: "timer"
        ) {
            SettingsPickerRow(
                title: L("Thời lượng"),
                selection: $durationSeconds,
                selectedTitle: durationTitle
            ) {
                Text(L("30 giây")).tag(30.0)
                Text(L("1 phút")).tag(60.0)
                Text(L("2 phút")).tag(120.0)
                Text(L("5 phút")).tag(300.0)
            }
        }
    }

    private var permissionSection: some View {
        SettingsCard(
            title: L("Quyền nhập liệu"),
            subtitle: L("Trạng thái quyền cần cho chế độ lau bàn phím"),
            icon: "checkmark.shield"
        ) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: appState.systemState.isTypingPermissionReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(appState.systemState.isTypingPermissionReady ? .green : .orange)

                    Text(permissionText)
                        .font(.body)
                        .foregroundStyle(.primary)

                    Spacer(minLength: 0)
                }

                if !appState.systemState.isTypingPermissionReady {
                    Button {
                        AppDelegate.current()?.continuePermissionGuidanceIfNeeded(forceOpenSystemSettings: true)
                    } label: {
                        Label(L("Cấp quyền nhập liệu"), systemImage: "arrow.up.forward.app")
                    }
                    .adaptiveBorderedButtonStyle()
                }
            }
            .padding(.vertical, 3)
        }
    }

    private var statusText: String {
        if snapshot.isActive {
            return L("Phím bấm sẽ bị bỏ qua. Chuột và trackpad vẫn dùng để dừng chế độ này.")
        }
        if appState.systemState.isTypingPermissionReady {
            return L("Bấm Bắt đầu rồi lau bàn phím. Chế độ sẽ tự tắt khi hết thời gian.")
        }
        return L("Cần quyền %@ và event tap sẵn sàng để chặn phím an toàn.", "\(PHTVAccessibilityPermissionNaming.displayName)")
    }

    private var permissionText: String {
        switch appState.systemState.typingRuntimeHealth.phase {
        case .ready:
            return L("Đã sẵn sàng")
        case .accessibilityRequired:
            return L("Cần cấp %@", "\(PHTVAccessibilityPermissionNaming.displayName)")
        case .waitingForEventTap:
            return L("Đã cấp quyền, đang khởi tạo bộ lắng nghe phím")
        case .relaunchPending:
            return L("Đang khởi động lại để nhận quyền mới")
        }
    }

    private func startCleaning() {
        snapshot = PHTVKeyboardCleaningService.startCleaning(durationSeconds: durationSeconds)
    }

    private func stopCleaning() {
        snapshot = PHTVKeyboardCleaningService.stopCleaning()
    }

    @MainActor
    private func refreshCleaningSnapshotLoop() async {
        while !Task.isCancelled {
            snapshot = PHTVKeyboardCleaningService.snapshot()
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    @MainActor
    private func observeCleaningStateChanges() async {
        for await notification in NotificationCenter.default.notifications(
            named: NotificationName.keyboardCleaningStateChanged
        ) {
            guard !Task.isCancelled else { return }
            if let nextSnapshot = notification.object as? PHTVKeyboardCleaningSnapshot {
                snapshot = nextSnapshot
            } else {
                snapshot = PHTVKeyboardCleaningService.snapshot()
            }
        }
    }
}

#Preview {
    KeyboardCleaningSettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 560)
}
