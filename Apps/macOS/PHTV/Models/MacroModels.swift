//
//  MacroModels.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

// MARK: - Macro Category

/// Danh mục gõ tắt
struct MacroCategory: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    var icon: String  // SF Symbol name
    var color: String // Hex color

    init(id: UUID = UUID(), name: String, icon: String = "folder.fill", color: String = "#007AFF") {
        self.id = id
        self.name = name
        self.icon = icon
        self.color = color
    }

    /// Danh mục mặc định "Chung"
    static let defaultCategory = MacroCategory(
        id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!,
        name: "Chung",
        icon: "folder.fill",
        color: "#007AFF"
    )

    /// Chuyển hex string sang Color
    var swiftUIColor: Color {
        Color(hex: color) ?? .blue
    }
}

// MARK: - Snippet Type

enum SnippetType: String, Codable, CaseIterable {
    case `static` = "static"      // Fixed text (default)
    case date = "date"            // Current date
    case time = "time"            // Current time
    case datetime = "datetime"    // Date and time
    case clipboard = "clipboard"  // Clipboard content
    case random = "random"        // Random from list
    case counter = "counter"      // Auto-increment number
    case systemTextReplacement = "systemTextReplacement" // Imported from macOS Text Replacements

    static let allCases: [SnippetType] = [
        .static,
        .date,
        .time,
        .datetime,
        .clipboard,
        .random,
        .counter
    ]

    var displayName: String {
        switch self {
        case .static: return L("Văn bản")
        case .date: return L("Ngày hiện tại")
        case .time: return L("Giờ hiện tại")
        case .datetime: return L("Ngày và giờ")
        case .clipboard: return "Clipboard"
        case .random: return L("Ngẫu nhiên")
        case .counter: return L("Bộ đếm")
        case .systemTextReplacement: return "Text Replacement macOS"
        }
    }

    /// What the dates are written with until something else is chosen.
    var defaultFormat: String? {
        switch self {
        case .date: "dd/MM/yyyy"
        case .time: "HH:mm:ss"
        case .datetime: "dd/MM/yyyy HH:mm"
        case .static, .clipboard, .random, .counter, .systemTextReplacement: nil
        }
    }

    var helpText: String {
        switch self {
        case .static: L("Văn bản cố định sẽ được thay thế")
        case .date: L("d là ngày, M là tháng, y là năm")
        case .time: L("H là giờ, m là phút, s là giây")
        case .datetime: L("d là ngày, M là tháng, y là năm, H là giờ, m là phút")
        case .clipboard: L("Dán nội dung đang có trong Clipboard")
        case .random: L("Cách nhau bằng dấu phẩy. Mỗi lần gõ ra một giá trị bất kỳ.")
        case .counter: L("Ra “HD1”, lần sau “HD2”… Mở lại PHTV thì đếm lại từ 1.")
        case .systemTextReplacement: L("Mục này được nhập tự động từ Thay thế văn bản của macOS")
        }
    }
}

// MARK: - Macro Item

struct MacroItem: Identifiable, Hashable, Codable {
    let id: UUID
    var shortcut: String
    var expansion: String
    var categoryId: UUID?  // nil = default category
    var snippetType: SnippetType = .static  // NEW: snippet type

    // MACRO INTELLIGENCE: Usage tracking for smart features
    var usageCount: Int = 0  // Number of times this macro was triggered
    var lastUsed: Date? = nil  // Last time this macro was used
    var createdDate: Date = Date()  // When this macro was created

    init(shortcut: String, expansion: String, categoryId: UUID? = nil, snippetType: SnippetType = .static) {
        self.id = UUID()
        self.shortcut = shortcut
        self.expansion = expansion
        self.categoryId = categoryId
        self.snippetType = snippetType
        self.usageCount = 0
        self.lastUsed = nil
        self.createdDate = Date()
    }

    // Backward compatible decoder
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        shortcut = try container.decode(String.self, forKey: .shortcut)
        expansion = try container.decode(String.self, forKey: .expansion)
        categoryId = try container.decodeIfPresent(UUID.self, forKey: .categoryId)
        snippetType = try container.decodeIfPresent(SnippetType.self, forKey: .snippetType) ?? .static

        // MACRO INTELLIGENCE: Backward compatible - default to 0/nil/now for old macros
        usageCount = try container.decodeIfPresent(Int.self, forKey: .usageCount) ?? 0
        lastUsed = try container.decodeIfPresent(Date.self, forKey: .lastUsed)
        createdDate = try container.decodeIfPresent(Date.self, forKey: .createdDate) ?? Date()
    }

    private enum CodingKeys: String, CodingKey {
        case id, shortcut, expansion, categoryId, snippetType
        case usageCount, lastUsed, createdDate  // MACRO INTELLIGENCE fields
    }
}

// MARK: - Macro Storage

enum MacroStorage {
    private static let corruptedBackupSuffix = ".corruptedBackup"

    static func engineBinaryData(from macros: [MacroItem]) -> Data {
        // Longer ones would not fit the lengths written below and spoil all that follow.
        let macros = macros.filter { $0.shortcut.utf8.count <= 255 && $0.expansion.utf8.count <= 65535 }
        var binaryData = Data()
        binaryData.appendUInt16(UInt16(truncatingIfNeeded: macros.count))

        for macro in macros {
            let shortcutData = macro.shortcut.data(using: .utf8) ?? Data()
            binaryData.appendUInt8(UInt8(truncatingIfNeeded: shortcutData.count))
            binaryData.append(shortcutData)

            let expansionData = macro.expansion.data(using: .utf8) ?? Data()
            binaryData.appendUInt16(UInt16(truncatingIfNeeded: expansionData.count))
            binaryData.append(expansionData)

            binaryData.appendUInt8(macro.snippetType.engineCode)
        }

        return binaryData
    }

    static func load(defaults: UserDefaults = .standard) -> [MacroItem] {
        guard let data = defaults.data(forKey: UserDefaultsKey.macroList) else {
            return []
        }
        if let decoded = decode(data, shouldLogError: false) {
            return decoded
        }

        // Self-heal corrupted payload to avoid decode errors on every launch.
        let backupKey = UserDefaultsKey.macroList + corruptedBackupSuffix
        defaults.set(data, forKey: backupKey)
        defaults.removeObject(forKey: UserDefaultsKey.macroList)
        PHTVLogger.shared.warning("[MacroStorage] Corrupted macro list was backed up to \(backupKey) and reset")
        return []
    }

    static func decode(_ data: Data, shouldLogError: Bool = true) -> [MacroItem]? {
        do {
            return try JSONDecoder().decode([MacroItem].self, from: data)
        } catch {
            if shouldLogError {
                PHTVLogger.shared.error("[MacroStorage] Failed to decode macro list: \(error.localizedDescription)")
            }
            return nil
        }
    }

    static func save(_ macros: [MacroItem], defaults: UserDefaults = .standard) -> Data? {
        do {
            let encoded = try JSONEncoder().encode(macros)
            defaults.set(encoded, forKey: UserDefaultsKey.macroList)
            return encoded
        } catch {
            PHTVLogger.shared.error("[MacroStorage] Failed to encode macro list: \(error.localizedDescription)")
            return nil
        }
    }

    static func postUpdated(macroId: UUID? = nil, action: String? = nil) {
        if let macroId, let action {
            NotificationCenter.default.post(
                name: NotificationName.macrosUpdated,
                object: nil,
                userInfo: [
                    NotificationUserInfoKey.macroId: macroId,
                    NotificationUserInfoKey.action: action
                ]
            )
            return
        }
        NotificationCenter.default.post(name: NotificationName.macrosUpdated, object: nil)
    }
}

private extension SnippetType {
    var engineCode: UInt8 {
        switch self {
        case .static:
            return 0
        case .date:
            return 1
        case .time:
            return 2
        case .datetime:
            return 3
        case .clipboard:
            return 4
        case .random:
            return 5
        case .counter:
            return 6
        case .systemTextReplacement:
            return 7
        }
    }
}

private extension Data {
    mutating func appendUInt8(_ value: UInt8) {
        var value = value
        Swift.withUnsafeBytes(of: &value) { rawBuffer in
            append(contentsOf: rawBuffer)
        }
    }

    mutating func appendUInt16(_ value: UInt16) {
        var valueLE = value.littleEndian
        Swift.withUnsafeBytes(of: &valueLE) { rawBuffer in
            append(contentsOf: rawBuffer)
        }
    }
}
