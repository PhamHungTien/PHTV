//
//  PHTVStandInTypist+System.swift
//  PHTV
//
//  Connects PHTVStandInTypist to PHTV and the Mac.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation

extension PHTVStandInTypist.World {
    @MainActor static let system = PHTVStandInTypist.World(
        uptime: { ProcessInfo.processInfo.systemUptime },
        // The lock screen keeps them for the password of the Mac.
        keysAreWithheld: { PHTVSecureInputService.isEnabled && PHTVSecureInputService.isSessionInUse() },
        holderPID: { PHTVSecureInputService.currentStatus().ownerPID },
        inputType: {
            guard PHTVManager.isInited(), PHTVManager.isEventTapEnabled(), PHTVManager.currentLanguage() != 0 else { return nil }
            // macOS writes Unicode only. The older code tables need their own fonts.
            switch CodeTable.from(index: Int(PHTVManager.currentCodeTable())) {
            case .unicode, .unicodeComposite: return Int(PHTVManager.currentInputType())
            case .tcvn, .vniWindows, .cp1258: return nil
            }
        },
        frontPID: { NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0 },
        windowTitle: { PHTVAccessibilityService.focusedWindowTitleForFrontmostAppValue() },
        place: { PHTVTypingPlaceInspector.look() },
        keys: {
            PHTVStandInTypist.KeyClock(
                typed: CGEventSource.counterForEventType(.hidSystemState, eventType: .keyDown),
                clicked: CGEventSource.counterForEventType(.hidSystemState, eventType: .leftMouseDown),
                secondsSinceLast: CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown),
                lastSeen: PHTVEventTapWatchdogService.lastMainTapMachTime)
        },
        takeKeyboard: { await PHTVKeyboardPulse.run($0, undo: $1) },
        keyboardChanged: { PHTVVietnameseInputMethodGuard.shared.refresh(reason: "stand-in") },
        defaults: .standard)
}
