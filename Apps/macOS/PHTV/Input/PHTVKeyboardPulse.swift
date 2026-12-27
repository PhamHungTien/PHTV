//
//  PHTVKeyboardPulse.swift
//  PHTV
//
//  Makes the app in front take up an input method at once.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit

/// An app does not notice an input method that another process selected: it
/// keeps typing with the one it has until it loses the keyboard and gets it
/// back. So an unseen panel holds the keyboard for a moment. The app stays in
/// front all the time, and what is typed meanwhile is passed on to it.
///
/// macOS ends the text input of a window a quarter of a second after it lost
/// the keyboard. Measured on macOS 27.3: with 230 ms or less the app often
/// went on as before, from 260 ms it always took up the new input method.
@MainActor
enum PHTVKeyboardPulse {
    static let duration: TimeInterval = 0.35

    enum Outcome: Equatable {
        case taken
        /// The user left the field meanwhile, and the next one may be for a
        /// password. The change was taken back.
        case leftField
        case refused
    }

    /// Waits this much longer for a gap in the typing, so that no key slips in
    /// between the ones that are passed on.
    private static let patience: TimeInterval = 0.5
    private static let gap: TimeInterval = 0.04

    private final class Panel: NSPanel {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }
    }

    /// Catches every key before PHTV's own menu could take it for a shortcut:
    /// ⌘Q is meant for the app in front.
    @MainActor
    private final class KeyCatcher {
        private var keys: [CGEvent] = []
        private(set) var lastKey: TimeInterval = 0
        private var monitor: Any?

        func takeKeys() -> [CGEvent] {
            defer { keys.removeAll() }
            return keys
        }

        func start() {
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
                guard let self else { return event }
                self.lastKey = ProcessInfo.processInfo.systemUptime
                if let key = event.cgEvent?.copy() { self.keys.append(key) }
                return nil
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }

    static func run(_ change: () -> Bool, undo: () -> Void) async -> Outcome {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let catcher = KeyCatcher()
        catcher.start()
        defer { catcher.stop() }
        let panel = makePanel()
        // macOS starts an input method only for something that takes text.
        let text = NSTextView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
        panel.contentView = text
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(text)
        defer { panel.close() }

        for _ in 0..<40 where !panel.isKeyWindow { await pause(0.005) }
        guard panel.isKeyWindow else { return .refused }

        let start = ProcessInfo.processInfo.systemUptime
        guard change() else {
            panel.orderOut(nil)
            _ = await passOn(from: catcher, to: front, undo: {})
            return .refused
        }
        while panel.isKeyWindow {
            let now = ProcessInfo.processInfo.systemUptime
            if now - start >= duration + patience { break }
            if now - start >= duration, now - catcher.lastKey >= gap { break }
            await pause(0.01)
        }
        panel.orderOut(nil)
        return await passOn(from: catcher, to: front, undo: undo) ? .leftField : .taken
    }

    /// Sends the caught keys to the app they were meant for. The keyboard may
    /// need a moment to get back there. Until then the keys end up here again,
    /// together with new ones, and are sent once more in the same order.
    private static func passOn(from catcher: KeyCatcher, to front: pid_t?, undo: () -> Void) async -> Bool {
        var leavesField = false
        for _ in 0..<6 {
            await pause(0.025)
            let keys = catcher.takeKeys()
            // In another app they would end up in the wrong place.
            guard !keys.isEmpty, NSWorkspace.shared.frontmostApplication?.processIdentifier == front else { break }
            if !leavesField, keys.contains(where: { $0.getIntegerValueField(.keyboardEventKeycode) == Int64(KeyCode.tab) }) {
                leavesField = true
                undo()
            }
            for key in keys {
                // Marked as PHTV's own, so the event tap leaves them alone.
                key.setIntegerValueField(.eventSourceUserData, value: EventSourceMarker.phtv)
                key.post(tap: .cghidEventTap)
            }
        }
        return leavesField
    }

    private static func makePanel() -> Panel {
        let panel = Panel(
            contentRect: NSRect(origin: NSScreen.main?.frame.origin ?? .zero, size: NSSize(width: 1, height: 1)),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.alphaValue = 0.01
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        panel.setAccessibilityElement(false)
        return panel
    }

    private static func pause(_ seconds: TimeInterval) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}
