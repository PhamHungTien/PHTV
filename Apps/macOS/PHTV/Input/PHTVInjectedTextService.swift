//
//  PHTVInjectedTextService.swift
//  PHTV
//
//  Recognises text that another program writes with made-up keys.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import CoreGraphics
import Darwin
import os

/// Snippet tools, password managers and dictation write by posting the A key
/// or the space bar with a text of its own. Nobody types that: composing it
/// would turn "aa" in a user name into "â", and send "a" for a whole sentence.
enum PHTVInjectedTextService {
    private struct Writer {
        var pid: Int64 = 0
        var wroteAt: UInt64 = 0
    }

    /// A text can contain a plain "a" or space, which looks like the key.
    private static let sameTextMs: UInt64 = 1000

    private static let lastWriter = OSAllocatedUnfairLock(initialState: Writer())

    static func isInjectedText(_ event: CGEvent, now: UInt64 = mach_absolute_time()) -> Bool {
        let keyCode = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        let pid = event.getIntegerValueField(.eventSourceUnixProcessID)
        // A keyboard has no process. Remote control programs do, but they send
        // the key the user pressed.
        guard pid > 0, keyCode == KEY_A || keyCode == KEY_SPACE,
              !PHTVEventContextBridgeService.hasOtherControlKey(withFlags: event.flags.rawValue),
              let key = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) else {
            return false
        }
        let text = text(of: event)
        guard !text.isEmpty else { return false }
        let isKey = text.lowercased() == self.text(of: key).lowercased()
        return lastWriter.withLock { writer in
            if isKey {
                return writer.pid == pid && PHTVTimingService.elapsedMs(from: writer.wroteAt, to: now) < sameTextMs
            }
            writer = Writer(pid: pid, wroteAt: now)
            return true
        }
    }

    private static func text(of event: CGEvent) -> String {
        var length = 0
        var units = [UniChar](repeating: 0, count: 20)
        event.keyboardGetUnicodeString(
            maxStringLength: units.count, actualStringLength: &length, unicodeString: &units)
        return String(decoding: units.prefix(length), as: UTF16.self)
    }
}
