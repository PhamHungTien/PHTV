//
//  CompletionStepView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

struct CompletionStepView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let isReady = appState.isTypingPermissionReady

        VStack(spacing: 18) {
            Spacer(minLength: 0)

            Image(systemName: isReady ? "checkmark.circle.fill" : "checkmark.circle")
                .font(.system(size: 60, weight: .regular))
                .foregroundStyle(isReady ? Color.green : Color.accentColor)
                .symbolEffect(.bounce, value: isReady)
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(isReady ? L("Sẵn sàng gõ tiếng Việt") : L("Đã lưu thiết lập"))
                    .font(.system(size: 26, weight: .bold))
                    .accessibilityAddTraits(.isHeader)

                Text(isReady
                     ? L("Vài điều nên nhớ khi bắt đầu:")
                     : L("Cấp quyền nhập liệu là PHTV gõ được ngay. PHTV sẽ nhắc lại khi cần."))
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: 10) {
                OnboardingFeatureRow(
                    icon: "menubar.rectangle",
                    text: L("Biểu tượng PHTV trên thanh menu cho biết đang gõ tiếng Việt hay tiếng Anh. Bấm vào để mở menu.")
                )
                OnboardingFeatureRow(
                    icon: "keyboard",
                    text: L("Nhấn \(appState.switchHotkeyDisplay) để đổi Việt/Anh.")
                )
                OnboardingFeatureRow(
                    icon: "book",
                    text: L("Xem lại hướng dẫn này trong Cài đặt › Thông tin.")
                )
            }
            .frame(maxWidth: 440, alignment: .leading)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }
}
