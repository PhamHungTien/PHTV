//
//  AboutView.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// What PHTV is, who makes it, and where to get help.
struct AboutView: View {
    @Environment(AppState.self) private var appState
    @State private var showDonateQR = false
    @State private var showOnboarding = false

    var body: some View {
        SettingsPage {
            header
            helpCard
            contactCard
            originCard
            supportCard
            Text(L("© \(String(Calendar.current.component(.year, from: Date()))) Phạm Hùng Tiến"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView(onDismiss: { showOnboarding = false })
                .environment(appState)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            AppIconView()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("PHTV")
                    .font(.title2.weight(.semibold))
                Text(L("Bộ gõ tiếng Việt cho macOS"))
                    .foregroundStyle(.secondary)
                Text(L("Phiên bản \(PHTVBuildInfo.displayVersion)"))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SettingsLayout.cardContentHorizontalPadding)
        .padding(.top, 4)
        .settingsName(L("Phiên bản"))
    }

    private var helpCard: some View {
        SettingsCard(L("Trợ giúp")) {
            SettingsActionRow(
                title: L("Xem lại hướng dẫn"),
                caption: L("Các bước thiết lập lần đầu"),
                button: L("Mở"),
                action: { showOnboarding = true }
            )
            SettingsDivider()
            AboutLinkRow(
                title: L("Hướng dẫn sử dụng"),
                label: "phamhungtien.com/PHTV",
                destination: URL(string: "https://phamhungtien.com/PHTV/")!
            )
        }
    }

    private var contactCard: some View {
        SettingsCard(L("Liên hệ")) {
            AboutLinkRow(
                title: L("Phát triển bởi"),
                label: L("Phạm Hùng Tiến"),
                destination: URL(string: "https://www.facebook.com/phamhungtien1404")!
            )
            SettingsDivider()
            AboutLinkRow(
                title: "Fanpage",
                label: "PHTV",
                destination: URL(string: "https://www.facebook.com/PHTVInput")!
            )
            SettingsDivider()
            AboutLinkRow(
                title: "Email",
                label: "contact@phamhungtien.com",
                destination: URL(string: "mailto:contact@phamhungtien.com")!
            )
        }
    }

    private var originCard: some View {
        SettingsCard(L("Nguồn gốc và giấy phép")) {
            AboutLinkRow(
                title: L("Bộ máy gõ làm từ"),
                label: "OpenKey · Mai Vũ Tuyên",
                destination: URL(string: "https://github.com/tuyenvm/OpenKey")!
            )
            SettingsDivider()
            AboutLinkRow(
                title: L("Cách gõ tham khảo"),
                label: "UniKey · Phạm Kim Long",
                destination: URL(string: "https://unikey.org/")!
            )
            SettingsDivider()
            AboutLinkRow(
                title: L("Giấy phép"),
                label: "GNU AGPL v3",
                destination: URL(string: "https://github.com/PhamHungTien/PHTV/blob/main/LICENSE")!
            )
            SettingsDivider()
            AboutLinkRow(
                title: L("Mã nguồn"),
                label: "GitHub",
                destination: PHTVCommunityLinks.sourceCode
            )
        }
    }

    private var supportCard: some View {
        SettingsCard {
            SettingsActionRow(
                title: L("Ủng hộ PHTV"),
                caption: L("Tặng sao trên GitHub, đăng ký kênh hoặc gửi qua mã QR"),
                button: L("Ủng hộ…"),
                action: { showDonateQR.toggle() }
            )
            .popover(isPresented: $showDonateQR, arrowEdge: .bottom) {
                DonateQRPopoverView()
            }
        }
    }
}

private struct AboutLinkRow: View {
    let title: String
    let label: String
    let destination: URL

    var body: some View {
        SettingsRow(title: title) {
            Link(label, destination: destination)
                .help(destination.absoluteString)
        }
    }
}

private struct AppIconView: View {
    var body: some View {
        if let path = Bundle.main.path(forResource: "Icon", ofType: "icns"), let icon = NSImage(contentsOfFile: path) {
            image(icon)
        } else if let icon = NSApp.applicationIconImage {
            image(icon)
        } else {
            Image(systemName: SettingsTab.typing.iconName)
                .font(.system(size: 40))
                .foregroundStyle(.tint)
        }
    }

    private func image(_ icon: NSImage) -> some View {
        Image(nsImage: icon)
            .resizable()
            .scaledToFit()
    }
}

#Preview {
    AboutView()
        .environment(AppState.shared)
        .frame(width: 560, height: 700)
}
