//
//  PHTVSheetQuitPolicy.swift
//  PHTV
//
//  Lets PHTV quit while a sheet is open.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit

/// AppKit refuses to quit an app that shows a sheet: "Thoát PHTV", ⌘Q, the
/// restart of an update and PHTV's own restart all did nothing while the setup
/// or the release notes were open. None of PHTV's sheets holds unsaved work,
/// so none of them has to stand in the way.
@MainActor
enum PHTVSheetQuitPolicy {
    private static var observer: NSObjectProtocol?

    static func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: NSWindow.willBeginSheetNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                // The sheet is attached right after this notification.
                await Task.yield()
                allowQuittingWithOpenSheets()
            }
        }
    }

    static func allowQuittingWithOpenSheets() {
        for window in NSApp.windows {
            window.attachedSheet?.preventsApplicationTerminationWhenModal = false
        }
    }
}
