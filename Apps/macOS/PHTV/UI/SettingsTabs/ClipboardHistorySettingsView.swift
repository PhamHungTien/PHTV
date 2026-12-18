//
//  ClipboardHistorySettingsView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

struct ClipboardHistorySettingsView: View {
    var manager = ClipboardHistoryManager.shared

    var body: some View {
        ScrollView {
            LazyVStack(spacing: SettingsLayout.sectionSpacing) {
                SettingsCard(
                    title: L("Lịch sử Clipboard"),
                    icon: "doc.on.clipboard.fill"
                ) {
                    ClipboardHotkeyConfigView()
                }

                SettingsCard(
                    title: L("Mục đã lưu"),
                    subtitle: L("Nội dung cố định được sắp xếp theo nhóm và không bị xoá cùng lịch sử."),
                    icon: "bookmark.fill",
                    displaysSubtitle: false
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        SettingsRowLayout {
                            HStack(spacing: 10) {
                                Label(L("%@ mục", "\(manager.savedLibrary.items.count)"), systemImage: "bookmark")
                                    .foregroundStyle(.secondary)
                                Label(L("%@ nhóm", "\(manager.savedLibrary.groups.count)"), systemImage: "folder")
                                    .foregroundStyle(.secondary)

                            }

                            Button(L("Mở Mục đã lưu")) {
                                manager.show(section: .saved)
                            }
                            .adaptiveProminentButtonStyle()
                        }

                        Label(
                            L("Lưu cục bộ, không mã hoá."),
                            systemImage: "lock.open.trianglebadge.exclamationmark"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: SettingsLayout.sectionSpacing)
            }
            .settingsPageFrame()
        }
        .settingsBackground()
    }
}

#Preview {
    ClipboardHistorySettingsView()
        .environment(AppState.shared)
        .frame(width: 500, height: 560)
}
