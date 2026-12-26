//
//  PHTVInstallLocation.swift
//  PHTV
//
//  Moves PHTV out of the disk image it was downloaded in.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation

/// People often open PHTV right in the disk image instead of dragging it to
/// Applications. It runs, but the copy goes away with the image, "Choose
/// App…" in System Settings doesn't find it, and it can't open at login.
enum PHTVInstallLocation: Equatable, Sendable {
    /// Applications, or any other folder PHTV can stay in.
    case settled
    /// The disk image, or the read-only place macOS runs an app from when it
    /// was downloaded and never moved.
    case temporary

    static func resolve(bundlePath: String, isOnReadOnlyVolume: Bool) -> Self {
        if bundlePath.contains("/AppTranslocation/") { return .temporary }
        return bundlePath.hasPrefix("/Volumes/") && isOnReadOnlyVolume ? .temporary : .settled
    }

    static var current: Self {
        let url = Bundle.main.bundleURL
        let isReadOnly = (try? url.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly ?? false
        return resolve(bundlePath: url.path, isOnReadOnlyVolume: isReadOnly)
    }
}

enum PHTVInstaller {
    static let applicationsDirectory = URL(fileURLWithPath: "/Applications", isDirectory: true)

    /// Offers to move PHTV to Applications. True when this copy is about to
    /// quit because the one in Applications takes over.
    @MainActor
    static func offerMoveIfNeeded() -> Bool {
        guard PHTVInstallLocation.current == .temporary else { return false }

        let source = Bundle.main.bundleURL
        let target = applicationsDirectory.appendingPathComponent("PHTV.app", isDirectory: true)
        let isInstalled = hasSameOrNewerCopy(at: target, than: source)

        let alert = NSAlert()
        alert.messageText = isInstalled
            ? L("PHTV đã có trong thư mục Ứng dụng")
            : L("Chuyển PHTV vào thư mục Ứng dụng?")
        alert.informativeText = isInstalled
            ? L("Bạn đang mở bản nằm trong tệp cài đặt. Dùng bản đã cài để macOS nhớ quyền gõ và PHTV tự mở cùng máy.")
            : L("PHTV đang chạy trong tệp cài đặt. Chuyển vào Ứng dụng thì macOS mới nhớ quyền gõ và PHTV mới tự mở cùng máy.")
        alert.addButton(withTitle: isInstalled ? L("Mở bản đã cài") : L("Chuyển và mở lại"))
        alert.addButton(withTitle: L("Để sau"))
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return false }

        do {
            if !isInstalled { try install(from: source, to: target) }
            try openAfterQuitting(target)
            return true
        } catch {
            NSLog("[Installer] Could not move PHTV to Applications: %@", error.localizedDescription)
            explainMovingByHand(diskImage: source.deletingLastPathComponent())
            return false
        }
    }

    /// Copies next to the target first, so a copy that fails halfway never
    /// replaces a working one.
    static func install(from source: URL, to target: URL) throws {
        let files = FileManager.default
        let staging = target.deletingLastPathComponent()
            .appendingPathComponent(".PHTV-\(UUID().uuidString).app", isDirectory: true)
        defer { try? files.removeItem(at: staging) }

        try files.copyItem(at: source, to: staging)
        // The person has already agreed to open this download. Left in place,
        // the mark makes macOS run the new copy from a read-only place again.
        removeDownloadMark(from: staging)

        if files.fileExists(atPath: target.path) {
            _ = try files.replaceItemAt(target, withItemAt: staging)
        } else {
            try files.moveItem(at: staging, to: target)
        }
    }

    static func hasSameOrNewerCopy(at target: URL, than source: URL) -> Bool {
        guard let installed = Bundle(url: target), let own = Bundle(url: source),
              installed.bundleIdentifier == own.bundleIdentifier,
              let installedVersion = installed.infoDictionary?["CFBundleShortVersionString"] as? String,
              let ownVersion = own.infoDictionary?["CFBundleShortVersionString"] as? String else {
            return false
        }
        return installedVersion.compare(ownVersion, options: .numeric) != .orderedAscending
    }

    private static func removeDownloadMark(from bundle: URL) {
        let contents = FileManager.default.enumerator(at: bundle, includingPropertiesForKeys: nil)
        var item: URL? = bundle
        while let url = item {
            removexattr(url.path, "com.apple.quarantine", XATTR_NOFOLLOW)
            item = contents?.nextObject() as? URL
        }
    }

    @MainActor
    private static func openAfterQuitting(_ app: URL) throws {
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = phtvDeferredRelaunchProcessArguments(
            parentPID: ProcessInfo.processInfo.processIdentifier,
            bundlePath: app.path,
            launchArguments: []
        )
        helper.standardInput = nil
        helper.standardOutput = FileHandle.nullDevice
        helper.standardError = FileHandle.nullDevice
        try helper.run()
        NSApp.terminate(nil)
    }

    @MainActor
    private static func explainMovingByHand(diskImage: URL) {
        let alert = NSAlert()
        alert.messageText = L("macOS không cho PHTV tự chuyển")
        alert.informativeText = L("Bạn kéo biểu tượng PHTV vào thư mục Ứng dụng (Applications), rồi mở PHTV từ đó.")
        alert.addButton(withTitle: L("Đã hiểu"))
        alert.runModal()
        if diskImage.path.hasPrefix("/Volumes/") { NSWorkspace.shared.open(diskImage) }
        NSWorkspace.shared.open(applicationsDirectory)
    }
}
