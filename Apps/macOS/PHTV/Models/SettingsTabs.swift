//
//  SettingsTabs.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// The pages of Settings. Each one answers one question of the user; a setting
/// lives on exactly one of them.
enum SettingsTab: String, CaseIterable, Identifiable {
    case typing = "Bộ gõ"
    case macro = "Gõ tắt"
    case apps = "Ứng dụng"
    case hotkeys = "Phím tắt"
    case phtvPicker = "Emoji & GIF"
    case clipboardHistory = "Clipboard"
    case convertTool = "Chuyển đổi bảng mã"
    case keyboardCleaning = "Lau bàn phím"
    case general = "Cài đặt chung"
    case bugReport = "Báo lỗi"
    case about = "Thông tin"

    nonisolated var id: String { rawValue }
    nonisolated var title: String { L(key: rawValue) }

    nonisolated var iconName: String {
        switch self {
        case .typing: return "keyboard"
        case .macro: return "character.cursor.ibeam"
        case .apps: return "square.grid.2x2"
        case .hotkeys: return "command"
        case .phtvPicker: return "face.smiling"
        case .clipboardHistory: return "doc.on.clipboard"
        case .convertTool: return "arrow.left.arrow.right"
        case .keyboardCleaning: return "bubbles.and.sparkles"
        case .general: return "gearshape"
        case .bugReport: return "ladybug"
        case .about: return "info.circle"
        }
    }
}

/// The groups of the sidebar: how to type, the tools that come along, and PHTV itself.
enum SettingsTabSection: String, CaseIterable, Identifiable {
    case typing = "Gõ tiếng Việt"
    case tools = "Tiện ích"
    case app = "PHTV"

    nonisolated var id: String { rawValue }
    nonisolated var title: String { L(key: rawValue) }

    nonisolated var tabs: [SettingsTab] {
        switch self {
        case .typing: return [.typing, .macro, .apps, .hotkeys]
        case .tools: return [.phtvPicker, .clipboardHistory, .convertTool, .keyboardCleaning]
        case .app: return [.general, .bugReport, .about]
        }
    }
}
