//
//  KeyboardCleaningSettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// Holds every key back for a while, so the keyboard can be wiped.
struct KeyboardCleaningSettingsView: View {
    @Environment(AppState.self) private var appState
    @AppStorage(UserDefaultsKey.keyboardCleaningDuration) private var duration = Defaults.keyboardCleaningDuration
    @State private var snapshot = PHTVKeyboardCleaningService.snapshot()

    private var isReady: Bool { appState.systemState.isTypingPermissionReady }

    var body: some View {
        SettingsPage {
            SettingsCard {
                status
                SettingsDivider()
                SettingsPickerRow(
                    title: L("Thời gian chặn phím"),
                    selectedTitle: Self.title(of: duration),
                    selection: $duration
                ) {
                    ForEach([30.0, 60, 120, 300], id: \.self) { Text(Self.title(of: $0)).tag($0) }
                }
                .disabled(snapshot.isActive)
            }
        }
        .task { await followService() }
        .task(id: snapshot.isActive) {
            while snapshot.isActive, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                snapshot = PHTVKeyboardCleaningService.snapshot()
            }
        }
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingsRowLayout {
                HStack(spacing: 12) {
                    Image(systemName: snapshot.isActive ? "lock.fill" : SettingsTab.keyboardCleaning.iconName)
                        .font(.title)
                        .foregroundStyle(snapshot.isActive ? Color.accentColor : .secondary)
                        .frame(width: 36)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(snapshot.isActive ? L("Đang chặn bàn phím") : L("Lau bàn phím"))
                            .font(.headline)
                        Text(explanation)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                button
            }
            if snapshot.isActive {
                ProgressView(value: snapshot.progress)
                    .accessibilityLabel(explanation)
            }
        }
        .padding(.vertical, 10)
        .settingsName(SettingsTab.keyboardCleaning.title)
    }

    @ViewBuilder
    private var button: some View {
        if snapshot.isActive {
            Button(L("Dừng")) { snapshot = PHTVKeyboardCleaningService.stopCleaning() }
                .adaptiveProminentButtonStyle()
        } else if isReady {
            Button(L("Bắt đầu")) { snapshot = PHTVKeyboardCleaningService.startCleaning(durationSeconds: duration) }
                .adaptiveProminentButtonStyle()
        } else {
            Button(L("Cấp quyền…")) {
                AppDelegate.current()?.continuePermissionGuidanceIfNeeded(forceOpenSystemSettings: true)
            }
            .adaptiveProminentButtonStyle()
            .tint(.orange)
        }
    }

    private var explanation: String {
        if snapshot.isActive { return L("\(snapshot.remainingSeconds) giây còn lại") }
        return isReady
            ? L("Mọi phím bị bỏ qua cho đến khi hết giờ. Chuột và trackpad vẫn dùng được.")
            : L("PHTV cần quyền gõ tiếng Việt thì mới chặn được phím.")
    }

    private static func title(of duration: Double) -> String {
        let seconds = Int(duration)
        return seconds % 60 == 0 ? L("\(seconds / 60) phút") : L("\(seconds) giây")
    }

    private func followService() async {
        for await _ in NotificationCenter.default.notifications(named: NotificationName.keyboardCleaningStateChanged) {
            snapshot = PHTVKeyboardCleaningService.snapshot()
        }
    }
}

#Preview {
    KeyboardCleaningSettingsView()
        .environment(AppState.shared)
        .frame(width: 560, height: 560)
}
