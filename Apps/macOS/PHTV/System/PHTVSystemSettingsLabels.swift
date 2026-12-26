//
//  PHTVSystemSettingsLabels.swift
//  PHTV
//
//  The words System Settings shows while someone grants the typing permission.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// A guide only helps when its button names match the ones on screen. macOS
/// renamed this pane twice in version 27 and translates every button, so PHTV
/// reads the words from macOS itself, in the language of the Mac rather than
/// PHTV's own. The built-in copy covers a macOS that moved its files.
struct PHTVSystemSettingsLabels: Equatable, Sendable {
    /// "System Settings"
    var settingsApp: String
    /// "Privacy & Security"
    var privacyPane: String
    /// "System & App Protection Override"
    var permissionPane: String
    /// "Choose App…", the first item of the + menu.
    var chooseAppMenuItem: String
    /// "Recently Requested", the heading PHTV is listed under.
    var recentlyRequested: String
    /// "Choose Apps for “%@” to Control"
    var chooseTitleFormat: String
    /// "Override System Protections"
    var overrideButton: String
    /// "Choose Apps", the highlighted button that does not work for typing.
    var chooseAppsButton: String
    /// "Your Mac will not be able to protect your data from “%@”."
    var reviewTitleFormat: String
    /// The five things to confirm, top to bottom.
    var reviewItems: [String]
    /// "OK"
    var confirmButton: String
    /// "Undo", what the button says once it was clicked.
    var undoButton: String
    /// "Allow System & App Protection Override"
    var allowButton: String
    /// "Control Your Entire Mac and All Apps"
    var allAppsSwitch: String
    /// "Cancel"
    var cancelButton: String
    /// "Open", in the window to choose an app.
    var openButton: String

    static let current = load()

    func chooseTitle(appName: String) -> String {
        Self.fill(chooseTitleFormat, with: appName)
    }

    func reviewTitle(appName: String) -> String {
        Self.fill(reviewTitleFormat, with: appName)
    }

    private static func fill(_ format: String, with value: String) -> String {
        format
            .replacingOccurrences(of: "%1$@", with: value)
            .replacingOccurrences(of: "%@", with: value)
    }
}

// MARK: - Reading from macOS

extension PHTVSystemSettingsLabels {
    /// One translation table of a macOS bundle: language → key → text.
    typealias Table = [String: [String: String]]

    enum Source: CaseIterable, Sendable {
        /// Buttons and texts of the Privacy & Security pane.
        case privacyPane
        /// The name of that pane.
        case privacyPaneInfo
        /// The name of the System Settings app.
        case settingsAppInfo
        /// Buttons of the window to choose a file.
        case openPanel

        var path: String {
            let pane = "/System/Library/ExtensionKit/Extensions/SecurityPrivacyExtension.appex/Contents/Resources"
            switch self {
            case .privacyPane: return pane + "/Localizable.loctable"
            case .privacyPaneInfo: return pane + "/InfoPlist.loctable"
            case .settingsAppInfo: return "/System/Applications/System Settings.app/Contents/Resources/InfoPlist.loctable"
            case .openPanel: return "/System/Library/Frameworks/AppKit.framework/Resources/SavePanel.loctable"
            }
        }
    }

    static func load(
        preferredLanguages: [String] = PHTVLocalization.globalPreferredLanguages(),
        operatingSystemVersion: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion,
        table: (Source) -> Table = readTable
    ) -> Self {
        var labels = builtIn(
            language: PHTVLocalization.systemLanguage(preferredLanguages: preferredLanguages),
            operatingSystemVersion: operatingSystemVersion
        )
        let pane = Lookup(table: table(.privacyPane), preferredLanguages: preferredLanguages)
        let paneInfo = Lookup(table: table(.privacyPaneInfo), preferredLanguages: preferredLanguages)
        let appInfo = Lookup(table: table(.settingsAppInfo), preferredLanguages: preferredLanguages)
        let openPanel = Lookup(table: table(.openPanel), preferredLanguages: preferredLanguages)

        appInfo.read("CFBundleDisplayName", into: &labels.settingsApp)
        paneInfo.read("CFBundleDisplayName", into: &labels.privacyPane)
        pane.read("ACCESSIBILITY", into: &labels.permissionPane)
        pane.read("ACCESSIBILITY_ADD_MENU_CHOOSE_APP", into: &labels.chooseAppMenuItem)
        pane.read("ACCESSIBILITY_ADD_MENU_RECENTLY_REQUESTED", into: &labels.recentlyRequested)
        pane.read("ACCESSIBILITY_ADD_TITLE %@", into: &labels.chooseTitleFormat)
        pane.read("ACCESSIBILITY_ADD_BYPASS", into: &labels.overrideButton)
        pane.read("ACCESSIBILITY_ADD_CHOOSE_APPS", into: &labels.chooseAppsButton)
        pane.read("BYPASS_REVIEW_TITLE %@", into: &labels.reviewTitleFormat)
        pane.read("BYPASS_APPROVAL_OK", into: &labels.confirmButton)
        pane.read("BYPASS_APPROVAL_UNCONFIRM", into: &labels.undoButton)
        pane.read("ACCESSIBILITY_BYPASS_ALLOW", into: &labels.allowButton)
        pane.read("ACCESSIBILITY_DESTINATIONS_GLOBAL_SWITCH", into: &labels.allAppsSwitch)
        pane.read("CANCEL", into: &labels.cancelButton)
        openPanel.read("Open", into: &labels.openButton)

        let reviewItems = [
            "BYPASS_REVIEW_ALL_DATA",
            "BYPASS_REVIEW_HIDDEN_PHOTOS",
            "BYPASS_REVIEW_WEBSITES",
            "ACCESSIBILITY_BYPASS_CONTROL_MAC_TITLE",
            "ACCESSIBILITY_BYPASS_MONITOR_TITLE",
        ].compactMap(pane.text)
        if reviewItems.count == labels.reviewItems.count {
            labels.reviewItems = reviewItems
        }
        return labels
    }

    static func readTable(_ source: Source) -> Table {
        table(from: NSDictionary(contentsOfFile: source.path) as? [String: Any] ?? [:])
    }

    /// Files shared with other Apple devices split a language by device, as in
    /// "en~mac" and "en~appletv". Only the Mac's words are on this screen.
    static func table(from languages: [String: Any]) -> Table {
        var table = Table()
        // "en" sorts before "en~mac", which holds what differs on the Mac.
        for (name, texts) in languages.sorted(by: { $0.key < $1.key }) {
            let parts = name.split(separator: "~", maxSplits: 1)
            guard let language = parts.first, parts.count == 1 || parts[1] == "mac",
                  let texts = (texts as? [String: Any])?.compactMapValues({ $0 as? String }) else {
                continue
            }
            table[String(language), default: [:]].merge(texts) { _, mac in mac }
        }
        return table
    }

    /// Texts in the first of the person's languages that macOS ships in.
    private struct Lookup {
        private let tables: [[String: String]]

        init(table: Table, preferredLanguages: [String]) {
            let languages = Bundle.preferredLocalizations(
                from: table.keys.filter { $0 != "LocProvenance" }.sorted(),
                forPreferences: preferredLanguages
            )
            // Regional tables such as en_GB hold only what differs from en.
            tables = (languages + languages.compactMap { $0.split(separator: "_").first.map(String.init) } + ["en"])
                .compactMap { table[$0] }
        }

        func text(_ key: String) -> String? {
            tables.lazy.compactMap { $0[key] }.first { !$0.isEmpty }
        }

        func read(_ key: String, into value: inout String) {
            if let text = text(key) { value = text }
        }
    }
}

// MARK: - Built-in copy

extension PHTVSystemSettingsLabels {
    /// What macOS 27.3 says, for a Mac whose own tables could not be read.
    static func builtIn(
        language: PHTVInterfaceLanguage,
        operatingSystemVersion version: OperatingSystemVersion
    ) -> Self {
        var labels = language == .vietnamese ? vietnamese : english
        if version.majorVersion < 27 {
            labels.permissionPane = language == .vietnamese ? "Trợ năng" : "Accessibility"
        } else if version.majorVersion == 27, version.minorVersion < 3 {
            labels.permissionPane = "Device Control and Data Access"
        }
        return labels
    }

    private static let vietnamese = Self(
        settingsApp: "Cài đặt hệ thống",
        privacyPane: "Quyền riêng tư & Bảo mật",
        permissionPane: "Ghi đè biện pháp bảo vệ hệ thống & ứng dụng",
        chooseAppMenuItem: "Chọn ứng dụng…",
        recentlyRequested: "Đã yêu cầu gần đây",
        chooseTitleFormat: "Chọn các ứng dụng mà “%@” sẽ điều khiển",
        overrideButton: "Ghi đè biện pháp bảo vệ hệ thống",
        chooseAppsButton: "Chọn ứng dụng",
        reviewTitleFormat: "Máy Mac sẽ không thể bảo vệ dữ liệu của bạn khỏi “%@”.",
        reviewItems: [
            "Đọc, thay đổi, xóa và xuất tất cả dữ liệu của bạn",
            "Xem các ảnh bị ẩn và đã xóa gần đây",
            "Xem lịch sử và duyệt web như thể bạn đang thao tác trên trang web",
            "Điều khiển máy Mac, các ứng dụng và cài đặt của bạn",
            "Đọc và giám sát mọi thứ",
        ],
        confirmButton: "OK",
        undoButton: "Hoàn tác",
        allowButton: "Cho phép Ghi đè biện pháp bảo vệ hệ thống & ứng dụng",
        allAppsSwitch: "Điều khiển toàn bộ máy Mac và tất cả các ứng dụng của bạn",
        cancelButton: "Hủy",
        openButton: "Mở"
    )

    private static let english = Self(
        settingsApp: "System Settings",
        privacyPane: "Privacy & Security",
        permissionPane: "System & App Protection Override",
        chooseAppMenuItem: "Choose App…",
        recentlyRequested: "Recently Requested",
        chooseTitleFormat: "Choose Apps for “%@” to Control",
        overrideButton: "Override System Protections",
        chooseAppsButton: "Choose Apps",
        reviewTitleFormat: "Your Mac will not be able to protect your data from “%@”.",
        reviewItems: [
            "Read, Change, Delete, and Export All Your Data",
            "View Hidden and Recently Deleted Photos",
            "View History and Browse As You on Websites",
            "Control Your Mac, Apps, and Settings",
            "Read and Monitor Everything",
        ],
        confirmButton: "OK",
        undoButton: "Undo",
        allowButton: "Allow System & App Protection Override",
        allAppsSwitch: "Control Your Entire Mac and All Apps",
        cancelButton: "Cancel",
        openButton: "Open"
    )
}
