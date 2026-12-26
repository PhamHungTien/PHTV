//
//  PermissionGuideFlow.swift
//  PHTV
//
//  What to click in System Settings, for each version of macOS.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

struct PermissionGuideStep: Identifiable, Equatable, Sendable {
    enum Kind: String, CaseIterable, Sendable {
        /// + in the list, then PHTV under "Recently Requested".
        case addApp
        /// + in the list, then PHTV in the window to choose a file.
        case pickApp
        /// The left button, not the highlighted one.
        case chooseOverride
        /// OK on every item, then Allow.
        case confirmItems
        /// The switch beside PHTV, before macOS 27.3.
        case turnOn
        /// Touch ID or the password.
        case authenticate
    }

    let kind: Kind
    let title: String
    let detail: String
    /// Said at the moment macOS shows its warning.
    var reassurance: String?

    var id: Kind { kind }
}

enum PermissionGuideFlow: Equatable, Sendable {
    /// macOS 27.3 and later: people add the app and confirm a warning.
    case addWithOverride
    /// Earlier versions list the app with a switch.
    case listWithSwitch

    static var current: Self {
        PHTVAccessibilityPermissionNaming.asksWhichAppsToControl ? .addWithOverride : .listWithSwitch
    }

    var kinds: [PermissionGuideStep.Kind] {
        switch self {
        case .addWithOverride: return [.addApp, .chooseOverride, .confirmItems, .authenticate]
        case .listWithSwitch: return [.turnOn, .authenticate]
        }
    }

    /// `picksFile`: the + button opens a window to choose a file instead of
    /// its menu.
    func steps(labels: PHTVSystemSettingsLabels, appName: String, picksFile: Bool = false) -> [PermissionGuideStep] {
        kinds.map { kind in
            Self.step(kind == .addApp && picksFile ? .pickApp : kind, labels: labels, appName: appName)
        }
    }

    /// The step System Settings is waiting for. Nil when its windows say
    /// nothing about it, so the guide stays where it was.
    func stepIndex(for stage: PHTVSystemSettingsStage) -> Int? {
        let kind: PermissionGuideStep.Kind
        switch stage {
        case .closed, .other: return nil
        case .list, .addMenu, .appPicker: kind = self == .addWithOverride ? .addApp : .turnOn
        case .chooseAccess: kind = .chooseOverride
        case .review: kind = .confirmItems
        case .authentication: kind = .authenticate
        }
        return kinds.firstIndex(of: kind)
    }

    private static func step(
        _ kind: PermissionGuideStep.Kind,
        labels: PHTVSystemSettingsLabels,
        appName: String
    ) -> PermissionGuideStep {
        switch kind {
        case .addApp:
            return PermissionGuideStep(
                kind: kind,
                title: L("Bấm dấu + rồi chọn \(appName)"),
                detail: L("\(appName) nằm dưới dòng “\(labels.recentlyRequested)”. Không thấy thì bấm “\(labels.chooseAppMenuItem)” và chọn \(appName) trong thư mục Ứng dụng.")
            )
        case .pickApp:
            return PermissionGuideStep(
                kind: kind,
                title: L("Chọn \(appName) rồi bấm “\(labels.openButton)”"),
                detail: L("Bấm dấu +, macOS mở cửa sổ chọn ứng dụng. \(appName) nằm trong thư mục Ứng dụng.")
            )
        case .chooseOverride:
            return PermissionGuideStep(
                kind: kind,
                title: L("Bấm nút bên trái “\(labels.overrideButton)”"),
                detail: L("Đừng bấm nút “\(labels.chooseAppsButton)” sáng màu ở bên phải: bộ gõ cần hoạt động trong mọi ứng dụng.")
            )
        case .confirmItems:
            return PermissionGuideStep(
                kind: kind,
                title: L("Bấm “\(labels.confirmButton)” ở cả \(labels.reviewItems.count) mục"),
                detail: L("Cuộn xuống để thấy hết, rồi bấm “\(labels.allowButton)” ở dưới cùng."),
                reassurance: L("macOS hiện cảnh báo này cho mọi công cụ bàn phím. \(appName) xử lý phím ngay trên máy, không lưu và không gửi đi đâu.")
            )
        case .turnOn:
            return PermissionGuideStep(
                kind: kind,
                title: L("Bật công tắc cạnh \(appName)"),
                detail: L("Trong danh sách “\(labels.permissionPane)”. Chưa thấy \(appName) thì kéo biểu tượng bên dưới thả vào danh sách.")
            )
        case .authenticate:
            return PermissionGuideStep(
                kind: kind,
                title: L("Chạm Touch ID hoặc nhập mật khẩu"),
                detail: L("macOS hỏi để chắc rằng chính bạn cho phép. PHTV không nhìn thấy mật khẩu.")
            )
        }
    }
}
