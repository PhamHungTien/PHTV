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
final class PHTVKeyboardPulse {
    enum Outcome: Equatable {
        case taken
        /// The user left the field meanwhile, and the next one may be for a
        /// password. The change was taken back.
        case leftField
        case refused
    }

    static let duration: TimeInterval = 0.35
    /// The keys that were caught have to arrive before the next one is typed.
    /// Fingers need a while after each key, so the panel goes right after one,
    /// or when the user has stopped typing.
    static let patience: TimeInterval = 0.5
    static let quiet: TimeInterval = 0.12

    /// Whether the panel may go now. `sinceKey` counts from the last key it
    /// caught, nil when there was none.
    static func mayEnd(after elapsed: TimeInterval, sinceKey: TimeInterval?) -> Bool {
        guard elapsed >= duration else { return false }
        guard let sinceKey, elapsed < duration + patience else { return true }
        return sinceKey >= quiet
    }

    static func run(_ change: () -> Bool, undo: () -> Void) async -> Outcome {
        await PHTVKeyboardPulse().run(change, undo)
    }

    private final class Panel: NSPanel {
        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }
    }

    private let panel = Panel(
        contentRect: NSRect(origin: NSScreen.main?.frame.origin ?? .zero, size: NSSize(width: 1, height: 1)),
        styleMask: [.nonactivatingPanel, .borderless],
        backing: .buffered,
        defer: false)
    private let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
    private var monitor: Any?
    private var caught: [CGEvent] = []
    private var lastKey: TimeInterval?
    /// When the change was made; nil before that and once the panel is gone.
    private var start: TimeInterval?
    private var leavesField = false

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private func run(_ change: () -> Bool, _ undo: () -> Void) async -> Outcome {
        catchKeys()
        defer { stopCatchingKeys() }
        showPanel()
        defer { panel.close() }

        for _ in 0..<40 where !panel.isKeyWindow { await pause(0.005) }
        guard panel.isKeyWindow else { return .refused }
        let isChanged = change()
        start = now

        while isChanged, let start, panel.isKeyWindow {
            if Self.mayEnd(after: now - start, sinceKey: lastKey.map { now - $0 }) { break }
            await pause(0.01)
        }
        // Tab leads to another field, and that one may be for a password.
        if caught.contains(where: isTab) {
            leavesField = true
            undo()
        }
        giveBack()
        // Until the keyboard is back in the app in front, keys end up here
        // again, together with new ones. They are sent once more, in order.
        for _ in 0..<12 {
            await pause(0.012)
            passOn()
        }
        guard isChanged else { return .refused }
        return leavesField ? .leftField : .taken
    }

    private func isTab(_ key: CGEvent) -> Bool {
        key.getIntegerValueField(.keyboardEventKeycode) == Int64(KeyCode.tab)
    }

    // MARK: - Keys

    /// Catches every key before PHTV's own menu could take it for a shortcut:
    /// ⌘Q is meant for the app in front.
    private func catchKeys() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self else { return event }
            if let key = event.cgEvent?.copy() { self.caught.append(key) }
            guard event.type == .keyDown else { return nil }
            self.lastKey = self.now
            // The best moment to end: the next key is still a while away.
            if let start = self.start, self.now - start >= Self.duration, !self.caught.contains(where: self.isTab) {
                self.giveBack()
            }
            return nil
        }
    }

    private func stopCatchingKeys() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func giveBack() {
        guard start != nil else { return }
        start = nil
        panel.orderOut(nil)
        CATransaction.flush()
        usleep(3000)
        passOn()
    }

    private func passOn() {
        guard !caught.isEmpty else { return }
        let keys = caught
        caught.removeAll()
        // In another app they would end up in the wrong place.
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == front else { return }
        for key in keys {
            // Marked as PHTV's own, so the event tap leaves them alone.
            key.setIntegerValueField(.eventSourceUserData, value: EventSourceMarker.phtv)
            key.post(tap: .cghidEventTap)
        }
    }

    // MARK: - Panel

    private func showPanel() {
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
        // macOS starts an input method only for something that takes text.
        let text = NSTextView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
        panel.contentView = text
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(text)
    }

    private func pause(_ seconds: TimeInterval) async {
        try? await Task.sleep(for: .seconds(seconds))
    }
}
