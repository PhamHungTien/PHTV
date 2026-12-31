//
//  EmojiHotkeyManager.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Carbon

// MARK: - Emoji Hotkey Manager

/// Singleton manager for PHTV Picker hotkey
/// Monitors global keyboard events and triggers PHTV Picker when hotkey is pressed
/// Supports both key+modifier combos and modifier-only mode (including Fn key)
@MainActor
final class EmojiHotkeyManager {

    static let shared = EmojiHotkeyManager()

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var globalFlagsMonitor: Any?
    private var localFlagsMonitor: Any?
    private var settingsObservationTask: Task<Void, Never>?
    private var settingsRefreshTask: Task<Void, Never>?
    private var initialSyncTask: Task<Void, Never>?
    private let carbonHotkeyRegistration = PHTVCarbonHotkeyRegistration(
        signature: 0x50454D4A // "PEMJ"
    ) {
        Task { @MainActor in
            EmojiPickerManager.shared.show()
        }
    }
    private var isEnabled: Bool = false
    private var modifiers: NSEvent.ModifierFlags = .command
    private var keyCode: UInt16 = KeyCode.eKey

    // Modifier-only mode tracking
    private var lastModifierFlags: NSEvent.ModifierFlags = []
    private var keyPressedWhileModifiersHeld: Bool = false

    private var isModifierOnlyMode: Bool {
        keyCode == KeyCode.noKey
    }

    /// Relevant modifiers including Fn (.function)
    private static let relevantModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift, .function]

    private init() {
        settingsObservationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await _ in NotificationCenter.default.notifications(named: NotificationName.emojiHotkeySettingsChanged) {
                guard !Task.isCancelled else { break }
                self.handleSettingsChanged()
            }
        }

        // Delay initial sync slightly to avoid circular dependency during AppState.shared initialization.
        initialSyncTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard let self, !Task.isCancelled else { return }
            self.syncFromAppState(AppState.shared)
        }
    }

    private func handleSettingsChanged() {
        settingsRefreshTask?.cancel()
        settingsRefreshTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(50))
            guard let self, !Task.isCancelled else { return }
            self.syncFromAppState(AppState.shared)
        }
    }

    func syncFromAppState(_ appState: AppState, forceReregister: Bool = false) {
        let desiredEnabled = appState.enableEmojiHotkey
        let desiredModifiers = appState.emojiHotkeyModifiers
        let desiredKeyCode = appState.emojiHotkeyKeyCode
        let settingsChanged = (isEnabled != desiredEnabled)
            || (modifiers != desiredModifiers)
            || (keyCode != desiredKeyCode)

        guard settingsChanged || forceReregister else {
            return
        }

        // Keep manager state in sync before re-registering monitors.
        isEnabled = desiredEnabled
        modifiers = desiredModifiers
        keyCode = desiredKeyCode

        unregisterHotkey()
        if desiredEnabled {
            registerHotkey(modifiers: desiredModifiers, keyCode: desiredKeyCode)
        }
    }

    func refreshRegistrationFromAppState() {
        syncFromAppState(AppState.shared, forceReregister: true)
    }

    func registerHotkey(modifiers requestedModifiers: NSEvent.ModifierFlags, keyCode requestedKeyCode: UInt16) {
        unregisterHotkey()

        let (keyCode, modifiers) = PHTVHotkeyModifierOnlyNormalizer.normalized(
            keyCode: requestedKeyCode, modifiers: requestedModifiers)

        guard !PHTVHotkeyModifierOnlyNormalizer.isCleared(keyCode: keyCode, modifiersRaw: modifiers.rawValue) else {
            self.modifiers = modifiers
            self.keyCode = keyCode
            self.isEnabled = true
            return
        }

        let deviceFlagsMask = NSEvent.ModifierFlags(rawValue: 0x0001 | 0x0002 | 0x0004 | 0x0008 | 0x0010 | 0x0020 | 0x0040 | 0x2000)
        let allowedModifiersMask = Self.relevantModifiers.union(deviceFlagsMask)
        let filteredModifiers = modifiers.intersection(allowedModifiersMask)
        let normalizedModifiers = filteredModifiers.isEmpty ? NSEvent.ModifierFlags.command : filteredModifiers
        let normalizedKeyCode: UInt16
        if keyCode <= KeyCode.keyMask || keyCode == KeyCode.noKey {
            normalizedKeyCode = keyCode
        } else {
            normalizedKeyCode = KeyCode.eKey
        }

        self.modifiers = normalizedModifiers
        self.keyCode = normalizedKeyCode
        self.isEnabled = true

        // Capture values to avoid main-actor access from background thread
        let capturedKeyCode = self.keyCode
        let capturedModifiers = self.modifiers
        let capturedRelevantModifiers = Self.relevantModifiers

        if capturedKeyCode == KeyCode.noKey {
            // Modifier-only mode: monitor flagsChanged events
            registerModifierOnlyHotkey(capturedModifiers: capturedModifiers, relevantModifiers: capturedRelevantModifiers)
        } else if carbonHotkeyRegistration.register(modifiers: capturedModifiers, keyCode: capturedKeyCode) {
            // Carbon global hotkeys consume the key combo system-wide, so characters like Option+V do not leak through.
        } else {
            // Key+modifier mode: monitor keyDown events
            registerKeyDownHotkey(capturedKeyCode: capturedKeyCode, capturedModifiers: capturedModifiers, relevantModifiers: capturedRelevantModifiers)
        }
    }

    private func registerKeyDownHotkey(capturedKeyCode: UInt16, capturedModifiers: NSEvent.ModifierFlags, relevantModifiers: NSEvent.ModifierFlags) {
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleKeyEvent(event)
            }
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            // Quick check to consume event IMMEDIATELY if it matches hotkey
            // This prevents system beep sound
            guard event.keyCode == capturedKeyCode else {
                return event
            }

            guard self.matchesModifiers(expected: capturedModifiers, actual: event.modifierFlags) else {
                return event
            }

            // Match! Consume event immediately to prevent beep
            Task { @MainActor in
                EmojiHotkeyManager.shared.openEmojiPicker()
            }

            // Return nil to consume the event and prevent system beep
            return nil
        }
    }

    private func registerModifierOnlyHotkey(capturedModifiers: NSEvent.ModifierFlags, relevantModifiers: NSEvent.ModifierFlags) {
        let filteredCapturedModifiers = capturedModifiers.intersection(relevantModifiers)

        // Also monitor keyDown to track if any key is pressed while modifiers are held
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.keyPressedWhileModifiersHeld = true
            }
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.keyPressedWhileModifiersHeld = true
            }
            return event
        }

        // Monitor flagsChanged for modifier press/release
        globalFlagsMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleFlagsChanged(
                    event,
                    capturedModifiers: filteredCapturedModifiers,
                    relevantModifiers: relevantModifiers
                )
            }
        }

        localFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleFlagsChanged(
                    event,
                    capturedModifiers: filteredCapturedModifiers,
                    relevantModifiers: relevantModifiers
                )
            }
            return event
        }
    }

    private func handleFlagsChanged(_ event: NSEvent, capturedModifiers: NSEvent.ModifierFlags, relevantModifiers: NSEvent.ModifierFlags) {
        let currentFlags = event.modifierFlags
        let currentIndependent = currentFlags.intersection(relevantModifiers)
        let lastIndependent = lastModifierFlags.intersection(relevantModifiers)

        if currentIndependent.rawValue > lastIndependent.rawValue {
            // Pressing more modifiers
            lastModifierFlags = currentFlags
            keyPressedWhileModifiersHeld = false
        } else if currentIndependent.rawValue < lastIndependent.rawValue {
            // Releasing modifiers - check if the combo matched
            if !keyPressedWhileModifiersHeld && matchesModifiers(expected: capturedModifiers, actual: lastModifierFlags) {
                Task { @MainActor in
                    EmojiHotkeyManager.shared.openEmojiPicker()
                }
            }
            lastModifierFlags = currentFlags
            if currentIndependent.isEmpty {
                keyPressedWhileModifiersHeld = false
            }
        }
    }

    func unregisterHotkey() {
        carbonHotkeyRegistration.unregister()

        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
            globalMonitor = nil
        }

        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            localMonitor = nil
        }

        if let monitor = globalFlagsMonitor {
            NSEvent.removeMonitor(monitor)
            globalFlagsMonitor = nil
        }

        if let monitor = localFlagsMonitor {
            NSEvent.removeMonitor(monitor)
            localFlagsMonitor = nil
        }

        isEnabled = false
        lastModifierFlags = []
        keyPressedWhileModifiersHeld = false
    }

    @discardableResult
    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        guard event.keyCode == keyCode else {
            return false
        }

        guard matchesModifiers(expected: modifiers, actual: event.modifierFlags) else {
            return false
        }

        openEmojiPicker()
        return true
    }

    private func matchesModifiers(expected: NSEvent.ModifierFlags, actual: NSEvent.ModifierFlags) -> Bool {
        let relevant = expected.intersection(Self.relevantModifiers)
        let actualRelevant = actual.intersection(Self.relevantModifiers)
        guard relevant == actualRelevant else { return false }
        
        let expectedRaw = UInt64(expected.rawValue)
        let actualRaw = UInt64(actual.rawValue)
        
        // Alternate/Option
        if expected.contains(.option) {
            let leftExpected = (expectedRaw & 0x0020) != 0
            let rightExpected = (expectedRaw & 0x0040) != 0
            if leftExpected || rightExpected {
                let leftActual = (actualRaw & 0x0020) != 0
                let rightActual = (actualRaw & 0x0040) != 0
                if leftExpected && !leftActual { return false }
                if rightExpected && !rightActual { return false }
            }
        }
        
        // Command
        if expected.contains(.command) {
            let leftExpected = (expectedRaw & 0x0008) != 0
            let rightExpected = (expectedRaw & 0x0010) != 0
            if leftExpected || rightExpected {
                let leftActual = (actualRaw & 0x0008) != 0
                let rightActual = (actualRaw & 0x0010) != 0
                if leftExpected && !leftActual { return false }
                if rightExpected && !rightActual { return false }
            }
        }
        
        // Control
        if expected.contains(.control) {
            let leftExpected = (expectedRaw & 0x0001) != 0
            let rightExpected = (expectedRaw & 0x2000) != 0
            if leftExpected || rightExpected {
                let leftActual = (actualRaw & 0x0001) != 0
                let rightActual = (actualRaw & 0x2000) != 0
                if leftExpected && !leftActual { return false }
                if rightExpected && !rightActual { return false }
            }
        }
        
        // Shift
        if expected.contains(.shift) {
            let leftExpected = (expectedRaw & 0x0002) != 0
            let rightExpected = (expectedRaw & 0x0004) != 0
            if leftExpected || rightExpected {
                let leftActual = (actualRaw & 0x0002) != 0
                let rightActual = (actualRaw & 0x0004) != 0
                if leftExpected && !leftActual { return false }
                if rightExpected && !rightActual { return false }
            }
        }
        
        return true
    }

    private func openEmojiPicker() {
        EmojiPickerManager.shared.show()
    }

    private func modifierSymbols(_ modifiers: NSEvent.ModifierFlags) -> String {
        var symbols = ""
        if modifiers.contains(.function) { symbols += "fn" }
        if modifiers.contains(.control) { symbols += "⌃" }
        if modifiers.contains(.option) { symbols += "⌥" }
        if modifiers.contains(.shift) { symbols += "⇧" }
        if modifiers.contains(.command) { symbols += "⌘" }
        return symbols
    }

    private func keyCodeSymbol(_ keyCode: UInt16) -> String {
        switch keyCode {
        case 41: return ";"
        case KeyCode.eKey: return "E"
        case KeyCode.space: return "Space"
        case 44: return "/"
        case 39: return "'"
        case 43: return ","
        case 47: return "."
        default:
            if let char = keyCodeToCharacter(keyCode) {
                return String(char)
            }
            return "Key\(keyCode)"
        }
    }

    private func keyCodeToCharacter(_ keyCode: UInt16) -> Character? {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true)
        var length = 0
        event?.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &length, unicodeString: nil)

        if length > 0 {
            var chars: [UniChar] = Array(repeating: 0, count: length)
            event?.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &length, unicodeString: &chars)
            if let scalar = UnicodeScalar(chars[0]) {
                return Character(scalar)
            }
        }

        return nil
    }
}
