//
//  SettingsShortcutRecorder.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Carbon
import SwiftUI

/// A shortcut as it is pressed: the key, the modifiers, and the raw flags that
/// tell the left modifiers from the right ones.
struct RecordedShortcut {
    let keyCode: UInt16
    let modifiers: NSEvent.ModifierFlags
    let rawFlags: UInt64

    /// The bits macOS sets for one side of the keyboard.
    enum Side {
        static let leftControl: UInt64 = 0x0001
        static let leftShift: UInt64 = 0x0002
        static let rightShift: UInt64 = 0x0004
        static let leftCommand: UInt64 = 0x0008
        static let rightCommand: UInt64 = 0x0010
        static let leftOption: UInt64 = 0x0020
        static let rightOption: UInt64 = 0x0040
        static let rightControl: UInt64 = 0x2000
        static let all = leftControl | leftShift | rightShift | leftCommand | rightCommand
            | leftOption | rightOption | rightControl
    }

    func pressed(_ side: UInt64) -> Bool { rawFlags & side != 0 }

    /// A letter on its own would be taken away from typing.
    var isKeyWithoutModifier: Bool {
        modifiers.isDisjoint(with: [.command, .option, .control, .shift, .function])
            && !PHTVHotkeyModifierOnlyNormalizer.isModifierKeyCode(keyCode)
    }
}

/// Click the field, then press the keys.
struct SettingsShortcutRow: View {
    let title: String
    var caption: String?
    var needsModifier = false
    /// What is set now, nil if nothing is.
    let shortcut: String?
    let onRecord: (RecordedShortcut) -> Void
    let onClear: () -> Void
    @State private var isRecording = false

    var body: some View {
        SettingsRow(title: title, caption: caption) {
            if shortcut != nil, !isRecording {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .imageScale(.small)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L("Gỡ phím tắt"))
                .accessibilityLabel(L("Gỡ phím tắt"))
            }

            Button { isRecording = true } label: {
                SettingsShortcutRecorderLabel(
                    text: isRecording ? L("Nhấn phím...") : shortcut ?? L("Chưa đặt"),
                    isRecording: isRecording
                )
            }
            .buttonStyle(SettingsShortcutRecorderButtonStyle(isRecording: isRecording))
            .accessibilityLabel(title)
            .accessibilityValue(shortcut ?? L("Chưa đặt"))
            .background(UnifiedHotkeyEventHandler(
                isRecording: $isRecording,
                onCaptured: { keyCode, modifiers, rawFlags in
                    isRecording = false
                    let recorded = RecordedShortcut(keyCode: keyCode, modifiers: modifiers, rawFlags: rawFlags)
                    guard !needsModifier || !recorded.isKeyWithoutModifier else {
                        NSSound.beep()
                        return
                    }
                    onRecord(recorded)
                },
                onCancelled: { isRecording = false }
            ))
        }
    }
}

struct SettingsShortcutRecorderLabel: View {
    let text: String
    let isRecording: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isRecording ? "keyboard.badge.ellipsis" : "keyboard")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isRecording ? Color.accentColor : .secondary)
                .frame(width: 16)

            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isRecording ? Color.accentColor : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 0)
        }
    }
}

struct SettingsShortcutRecorderButtonStyle: ButtonStyle {
    let isRecording: Bool
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 10)
            .frame(width: SettingsLayout.controlWidth, height: 28, alignment: .leading)
            .background {
                PHTVRoundedRect(cornerRadius: 7)
                    .fill(backgroundColor)
                    .overlay {
                        PHTVRoundedRect(cornerRadius: 7)
                            .stroke(borderColor, lineWidth: isRecording ? 1.5 : 1)
                    }
            }
            .contentShape(PHTVRoundedRect(cornerRadius: 7))
            .opacity(configuration.isPressed ? 0.82 : 1)
    }

    private var backgroundColor: Color {
        if isRecording {
            return Color.accentColor.opacity(colorScheme == .dark ? 0.18 : 0.12)
        }
        return Color(NSColor.controlBackgroundColor)
    }

    private var borderColor: Color {
        if isRecording {
            return Color.accentColor.opacity(colorScheme == .dark ? 0.8 : 0.65)
        }
        return Color(NSColor.separatorColor).opacity(colorScheme == .dark ? 0.9 : 0.65)
    }
}

// MARK: - Unified Hotkey Capture Services

final class UnifiedHotkeyCaptureView: NSView {
    /// Caps Lock only says that it is on, and the arrow keys bring a mark of
    /// their own. Neither is part of a shortcut.
    private static let modifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift, .function]

    var onKeyPress: ((UInt16, NSEvent.ModifierFlags, UInt64) -> Void)?
    var onCancel: (() -> Void)?
    private var localMonitor: Any?
    private var maxModifiers: NSEvent.ModifierFlags = []
    private var maxRawFlags: UInt64 = 0
    private var keyDownHappened = false

    var isRecording = false {
        didSet {
            isRecording ? startRecording() : stopRecording()
        }
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
        if let window {
            center.addObserver(self, selector: #selector(windowDidResignKey),
                               name: NSWindow.didResignKeyNotification, object: window)
        }
        if isRecording {
            focusForCapture()
        }
    }

    /// Left waiting, it would take the next letter typed in this window.
    @objc private func windowDidResignKey(_ notification: Notification) {
        if isRecording { cancel() }
    }

    private func startRecording() {
        focusForCapture()
        guard localMonitor == nil else { return }
        maxModifiers = []
        maxRawFlags = 0
        keyDownHappened = false

        localMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
    }

    /// Returns the event if someone else should get it.
    func handle(_ event: NSEvent) -> NSEvent? {
        guard isRecording else { return event }

        switch event.type {
        case .leftMouseDown, .rightMouseDown:
            // Whoever clicks something else has changed their mind.
            cancel()
            return event

        case .flagsChanged:
            let flags = event.modifierFlags.intersection(Self.modifiers)
            if !flags.isEmpty {
                maxModifiers.formUnion(flags)
                maxRawFlags |= UInt64(event.modifierFlags.rawValue)
            } else if !maxModifiers.isEmpty && !keyDownHappened {
                if maxModifiersMatchKey(keyCode: event.keyCode, maxMods: maxModifiers) {
                    capture(keyCode: event.keyCode, modifiers: [], rawFlags: maxRawFlags)
                } else {
                    capture(keyCode: KeyCode.noKey, modifiers: maxModifiers, rawFlags: maxRawFlags)
                }
                return nil
            }
            return event

        case .keyDown:
            keyDownHappened = true
            let flags = event.modifierFlags.intersection(Self.modifiers)
            if event.keyCode == KeyCode.escape && flags.isEmpty {
                cancel()
            } else {
                capture(keyCode: event.keyCode, modifiers: flags,
                        rawFlags: UInt64(event.modifierFlags.rawValue) | maxRawFlags)
            }
            return nil

        default:
            return event
        }
    }

    fileprivate func stopRecording() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }

    private func focusForCapture() {
        window?.makeFirstResponder(self)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isRecording else { return }
            self.window?.makeFirstResponder(self)
        }
    }

    private func capture(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, rawFlags: UInt64) {
        isRecording = false
        Task { @MainActor [weak self] in
            self?.onKeyPress?(keyCode, modifiers, rawFlags)
        }
    }

    private func cancel() {
        isRecording = false
        Task { @MainActor [weak self] in
            self?.onCancel?()
        }
    }

    private func maxModifiersMatchKey(keyCode: UInt16, maxMods: NSEvent.ModifierFlags) -> Bool {
        switch keyCode {
        case 58, 61: return maxMods == [.option]
        case 59, 62: return maxMods == [.control]
        case 56, 60: return maxMods == [.shift]
        case 55, 54: return maxMods == [.command]
        case 63: return maxMods == [.function]
        default: return false
        }
    }
}

struct UnifiedHotkeyEventHandler: NSViewRepresentable {
    @Binding var isRecording: Bool
    var onCaptured: (UInt16, NSEvent.ModifierFlags, UInt64) -> Void
    var onCancelled: () -> Void

    func makeNSView(context: Context) -> NSView {
        let view = UnifiedHotkeyCaptureView()
        view.onKeyPress = { keyCode, modifiers, rawFlags in
            onCaptured(keyCode, modifiers, rawFlags)
        }
        view.onCancel = {
            onCancelled()
        }
        context.coordinator.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let captureView = nsView as? UnifiedHotkeyCaptureView {
            captureView.isRecording = isRecording
        }
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        (nsView as? UnifiedHotkeyCaptureView)?.stopRecording()
        coordinator.view = nil
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        var view: UnifiedHotkeyCaptureView?
    }
}

// MARK: - Names of keys

enum SettingsHotkeyKeyNameResolver {
    static func name(for keyCode: UInt16) -> String {
        // First try to get the actual character from the current keyboard layout.
        // This keeps display correct on QWERTZ, AZERTY, and other layouts.
        if let layoutKeyName = nameFromCurrentLayout(for: keyCode) {
            return layoutKeyName
        }

        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        case kVK_Delete: return "Delete"
        case kVK_Escape: return "Esc"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return "Home"
        case kVK_End: return "End"
        case kVK_PageUp: return "PgUp"
        case kVK_PageDown: return "PgDn"
        case kVK_ForwardDelete: return "⌦"
        default: return KeyCode.name(for: keyCode)
        }
    }

    private static func nameFromCurrentLayout(for keyCode: UInt16) -> String? {
        guard let inputSource = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let layoutDataRef = TISGetInputSourceProperty(inputSource, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }

        let propertyValue = Unmanaged<CFTypeRef>.fromOpaque(layoutDataRef).takeUnretainedValue()
        guard CFGetTypeID(propertyValue) == CFDataGetTypeID() else {
            return nil
        }
        let layoutData = unsafeDowncast(propertyValue, to: CFData.self)
        guard let keyboardLayoutPtr = CFDataGetBytePtr(layoutData) else {
            return nil
        }

        var deadKeyState: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var length: Int = 0
        let keyboardLayout = UnsafeRawPointer(keyboardLayoutPtr).bindMemory(
            to: UCKeyboardLayout.self,
            capacity: 1
        )

        let error = UCKeyTranslate(
            keyboardLayout,
            keyCode,
            UInt16(kUCKeyActionDown),
            0,
            UInt32(LMGetKbdType()),
            UInt32(kUCKeyTranslateNoDeadKeysMask),
            &deadKeyState,
            chars.count,
            &length,
            &chars
        )

        if error == noErr && length > 0 {
            let character = String(utf16CodeUnits: chars, count: length).uppercased()
            if !character.isEmpty,
               !character.trimmingCharacters(in: .whitespaces).isEmpty,
               character.unicodeScalars.first?.value ?? 0 >= 32 {
                return character
            }
        }

        return nil
    }
}
