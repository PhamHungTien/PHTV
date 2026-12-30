//
//  PHTVRuntimeUIBridgeService.swift
//  PHTV
//
//  Takes what the thread of the event tap decided to the main thread.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import os

@MainActor
enum PHTVRuntimeUIBridgeService {
    // MARK: - Shortcuts

    #if PHTV_TEST_HOST
    /// Gets the actions in place of the app.
    nonisolated static let testReceiver = OSAllocatedUnfairLock<(@Sendable (PHTVHotkeyAction) -> Void)?>(initialState: nil)
    #endif

    nonisolated static func perform(_ action: PHTVHotkeyAction) {
        #if PHTV_TEST_HOST
        if let receive = testReceiver.withLock({ $0 }) { return receive(action) }
        #endif
        Task { @MainActor in
            guard let delegate = AppDelegate.current() else { return }
            switch action {
            case .switchLanguage: delegate.onImputMethodChanged(true)
            case .convertClipboard: delegate.onQuickConvert()
            case .openPicker: delegate.onEmojiHotkeyTriggered()
            }
        }
    }

    // MARK: - Another app, another language

    static func refreshAfterSmartSwitchLanguageChange(_ language: Int32) {
        guard let delegate = AppDelegate.current() else { return }
        delegate.fillData()
        NotificationCenter.default.post(name: NotificationName.languageChangedFromSmartSwitch, object: NSNumber(value: language))
    }

    static func refreshAfterSmartSwitchCodeTableChange() { AppDelegate.current()?.fillData() }
}
