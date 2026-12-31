//
//  SettingsSearchModels.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// What the search of Settings can find: every setting once, by the name it
/// has on its page, and by the other words people have for it.
struct SettingsItem: Identifiable {
    var id: String { "\(tab.id):\(title)" }
    let title: String
    let tab: SettingsTab
    /// The setting this one belongs to and is only shown with.
    let parent: String?
    let keywords: [String]

    private init(_ title: String, _ tab: SettingsTab, under parent: String? = nil, _ keywords: [String]) {
        self.title = title
        self.tab = tab
        self.parent = parent
        self.keywords = keywords
    }

    static let allItems: [SettingsItem] = [
        // MARK: Bộ gõ
        SettingsItem("Kiểu gõ", .typing, [
            "phương pháp gõ", "telex", "vni", "simple telex", "input method"]),
        SettingsItem("Bảng mã", .typing, [
            "unicode", "tcvn3", "abc", "vni windows", "cp1258", "code table", "encoding"]),
        SettingsItem("Kiểm tra chính tả", .typing, ["spell check", "spelling", "sai chính tả"]),
        SettingsItem("Chính tả mới (oà, uý)", .typing, [
            "đặt dấu", "kiểu cũ", "òa", "úy", "modern orthography", "tone placement"]),
        SettingsItem("Tự khôi phục từ tiếng Anh", .typing, [
            "tự động khôi phục từ", "auto restore english", "english word", "terminal", "tẻminal",
            "tên riêng", "thuật ngữ", "từ được khôi phục", "không phải tiếng việt"]),
        SettingsItem("Phụ âm tùy chỉnh", .typing, ["z", "f", "w", "j", "dz", "custom consonants", "phụ âm bổ sung"]),
        SettingsItem("Viết hoa đầu câu", .typing, [
            "capitalize", "uppercase", "chữ hoa", "ký tự đầu", "ứng dụng không viết hoa"]),
        SettingsItem("Thêm dấu chấm khi gõ 2 lần phím cách", .typing, [
            "double space period", "hai dấu cách", "dấu chấm"]),
        SettingsItem("Gõ nhanh Telex", .typing, ["quick telex", "cc", "gg", "kk", "nn", "qq", "pp", "tt"]),
        SettingsItem("Phụ âm đầu nhanh", .typing, ["quick start consonant", "gõ nhanh", "f", "j", "w", "ph", "gi", "qu"]),
        SettingsItem("Phụ âm cuối nhanh", .typing, ["quick end consonant", "gõ nhanh", "g", "h", "k", "ng", "nh", "ch"]),
        SettingsItem("Bố cục bàn phím đặc biệt", .typing, [
            "keyboard layout", "compatibility", "tương thích", "dvorak", "colemak", "azerty", "qwertz"]),

        // MARK: Gõ tắt
        SettingsItem("Bật gõ tắt", .macro, ["macro", "text shortcut", "expansion", "viết tắt"]),
        SettingsItem("Danh sách gõ tắt", .macro, [
            "macro", "thêm gõ tắt", "sửa", "xóa", "add", "edit", "delete", "danh mục", "nhóm", "category",
            "nhập", "xuất", "import", "export", "tệp", "file", "snippet", "ngày", "giờ", "date", "time",
            "clipboard", "ngẫu nhiên", "random", "bộ đếm", "counter"]),
        SettingsItem("Gõ tắt trong chế độ tiếng Anh", .macro, ["macro english mode"]),
        SettingsItem("Viết hoa theo chữ đã gõ", .macro, ["tự động viết hoa macro", "auto caps macro", "capitalize"]),
        SettingsItem("Dùng Thay thế văn bản của macOS", .macro, ["text replacements", "làm mới"]),
        SettingsItem("Loại trừ gõ tắt khỏi ứng dụng", .macro, ["macro", "exclude", "tắt gõ tắt", "bundle id"]),

        // MARK: Ứng dụng
        SettingsItem("Nhớ chế độ Việt/Anh", .apps, [
            "ghi nhớ theo ứng dụng", "smart switch", "auto switch", "chuyển thông minh", "tự động chuyển"]),
        SettingsItem("Nhớ bảng mã", .apps, ["ghi nhớ theo ứng dụng", "remember code table", "encoding"]),
        SettingsItem("Tiếng Anh theo ứng dụng", .apps, [
            "English", "tiếng Anh", "luôn dùng tiếng Anh", "chỉ dùng tiếng Anh",
            "không gõ tiếng Việt", "tắt tiếng Việt", "khóa tiếng Việt", "khóa cứng", "tự chuyển",
            "ứng dụng", "app", "loại trừ", "exclude", "blacklist"]),
        SettingsItem("Gửi từng phím", .apps, [
            "send key step by step", "bật cho mọi ứng dụng", "mất chữ", "lặp chữ", "ổn định", "tương thích"]),

        // MARK: Phím tắt
        SettingsItem("Chuyển Việt/Anh", .hotkeys, [
            "hotkey", "shortcut", "phím tắt chuyển đổi", "chuyển chế độ", "phím chính", "phím phụ",
            "control", "shift", "option", "command", "tiếng việt", "tiếng anh"]),
        SettingsItem("Phát âm thanh khi chuyển", .hotkeys, ["beep", "sound", "tiếng bíp"]),
        SettingsItem("Âm lượng", .hotkeys, under: "Phát âm thanh khi chuyển", ["volume", "beep"]),
        SettingsItem("Khôi phục ký tự gốc", .hotkeys, [
            "hoàn tác", "restore key", "undo", "esc", "escape", "phím khôi phục"]),
        SettingsItem("Tạm dừng gõ tiếng Việt", .hotkeys, ["pause", "giữ phím", "phím tạm dừng", "option", "control"]),

        // MARK: Emoji & GIF
        SettingsItem("PHTV Picker", .phtvPicker, [
            "emoji", "gif", "sticker", "mặt cười", "biểu tượng cảm xúc", "character viewer", "😀", "😊", "🎉"]),
        SettingsItem("Mở bằng phím tắt", .phtvPicker, ["hotkey", "shortcut", "phím tắt PHTV Picker", "emoji"]),
        SettingsItem("Quyền riêng tư GIF & Sticker", .phtvPicker, ["privacy", "klipy", "quảng cáo"]),

        // MARK: Clipboard
        SettingsItem("Lịch sử Clipboard", .clipboardHistory, [
            "clipboard history", "pasteboard", "sao chép", "copy", "paste", "dán", "phím tắt", "hotkey"]),
        SettingsItem("Số mục tối đa", .clipboardHistory, under: "Lịch sử Clipboard", ["clipboard", "max items"]),
        SettingsItem("Tự động xóa mục cũ hơn", .clipboardHistory, under: "Lịch sử Clipboard", [
            "clipboard", "retention", "3 ngày", "1 tuần", "1 tháng"]),
        SettingsItem("Bỏ qua nội dung nhạy cảm", .clipboardHistory, under: "Lịch sử Clipboard", [
            "clipboard", "mật khẩu", "password", "sensitive"]),
        SettingsItem("Mục đã lưu", .clipboardHistory, [
            "clipboard", "nội dung thường dùng", "nhóm", "folder", "saved items", "dán nhanh"]),

        // MARK: Tiện ích khác
        SettingsItem("Chuyển đổi bảng mã", .convertTool, [
            "convert", "encoding", "unicode", "tcvn3", "abc", "vni", "cp1258", "tổ hợp", "clipboard", "nhận diện"]),
        SettingsItem("Lau bàn phím", .keyboardCleaning, [
            "clean keyboard", "cleanmykeyboard", "khóa phím", "chặn phím", "vệ sinh", "keyboard lock"]),
        SettingsItem("Thời gian chặn phím", .keyboardCleaning, ["duration", "thời lượng"]),

        // MARK: Cài đặt chung
        SettingsItem("Ngôn ngữ · Language", .general, [
            "ngôn ngữ giao diện", "interface language", "english", "tiếng anh", "tiếng việt", "vietnamese"]),
        SettingsItem("Khởi động cùng máy", .general, [
            "startup", "login item", "mở cùng hệ thống", "tự động mở", "đăng nhập"]),
        SettingsItem("Hiện biểu tượng trên Dock", .general, ["dock icon", "ẩn icon"]),
        SettingsItem("Cửa sổ Cài đặt luôn ở trên", .general, ["always on top", "ghim", "pin", "floating"]),
        SettingsItem("Hiển thị biểu tượng chữ V", .general, [
            "menu bar icon", "thanh menu", "ngôi sao", "vietnamese icon", "status bar"]),
        SettingsItem("Kích thước biểu tượng", .general, ["icon size", "thanh menu", "menu bar", "kích cỡ icon"]),
        SettingsItem("Kiểm tra cập nhật", .general, [
            "update", "phiên bản mới", "new version", "tần suất", "kiểm tra ngay"]),
        SettingsItem("Tự động tải và cài đặt", .general, ["auto update", "cập nhật tự động"]),
        SettingsItem("Xuất cấu hình", .general, ["export", "backup", "sao lưu", "xuất cài đặt", "tệp", "file"]),
        SettingsItem("Nhập cấu hình", .general, ["import", "restore", "khôi phục", "nhập cài đặt", "tệp", "file"]),
        SettingsItem("Khôi phục mặc định", .general, ["reset", "đặt lại", "xoá cài đặt", "làm lại từ đầu"]),
        SettingsItem("Gỡ cài đặt PHTV", .general, ["uninstall", "xoá ứng dụng", "gỡ bỏ"]),

        // MARK: Báo lỗi
        SettingsItem("Báo lỗi", .bugReport, ["bug", "report", "báo cáo", "feedback", "phản hồi", "góp ý"]),
        SettingsItem("Đính kèm", .bugReport, [
            "debug logs", "nhật ký", "crash", "thông tin hệ thống", "gỡ lỗi"]),
        SettingsItem("Gửi", .bugReport, ["send", "email", "github", "issue", "gửi báo lỗi"]),

        // MARK: Thông tin
        SettingsItem("Phiên bản", .about, ["about", "version", "thông tin ứng dụng", "phtv"]),
        SettingsItem("Xem lại hướng dẫn", .about, [
            "onboarding", "setup", "thiết lập", "quyền", "cấp quyền", "trợ năng", "accessibility", "permission"]),
        SettingsItem("Hướng dẫn sử dụng", .about, ["help", "website", "trợ giúp"]),
        SettingsItem("Liên hệ", .about, [
            "contact", "email", "contact@phamhungtien.com", "facebook", "fanpage", "PHTVInput", "tác giả"]),
        SettingsItem("Nguồn gốc và giấy phép", .about, [
            "license", "AGPL", "mã nguồn", "source code", "github", "openkey", "unikey"]),
        SettingsItem("Ủng hộ PHTV", .about, [
            "donate", "support", "qr", "momo", "paypal", "youtube", "đăng ký", "star", "tặng sao", "github"]),
    ]

    private static let searchIndex: [(item: SettingsItem, text: String)] = allItems.map { item in
        // Both languages, so a search works whichever one the interface uses.
        let names = [item.title, item.tab.rawValue].flatMap {
            [$0, PHTVLocalization.translate($0, to: .english)]
        }
        return (item, normalized((names + item.keywords).joined(separator: " ")))
    }

    static func search(_ query: String) -> [SettingsItem] {
        let terms = normalized(query).split(whereSeparator: { $0.isWhitespace })
        guard !terms.isEmpty else { return [] }
        return searchIndex.compactMap { entry in
            terms.allSatisfy { entry.text.contains($0) } ? entry.item : nil
        }
    }

    private static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
    }
}
