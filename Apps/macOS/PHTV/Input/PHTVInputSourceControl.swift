//
//  PHTVInputSourceControl.swift
//  PHTV
//
//  Reads and changes the keyboards and input methods of macOS.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Carbon
import Foundation

/// What PHTV needs to know about one macOS input source.
struct PHTVInputSourceDescriptor: Equatable, Sendable {
    let identifier: String
    let name: String
    let primaryLanguage: String?
    /// True for an input method, false for a plain keyboard layout.
    let isInputMethod: Bool

    /// An input method that turns Telex or VNI keys into Vietnamese itself:
    /// the one built into macOS, or another app's. The "Vietnamese" keyboard
    /// layout only prints the letters on its keys, so it does not count.
    var composesVietnamese: Bool {
        isInputMethod && primaryLanguage == "vi"
    }
}

/// The Vietnamese input method that comes with macOS.
enum PHTVSystemVietnameseInputMethod {
    /// Has to be on for any of its modes to work.
    static let identifier = "com.apple.inputmethod.VietnameseIM"

    enum Mode: String, CaseIterable, Sendable {
        case telex = "com.apple.inputmethod.VietnameseIM.VietnameseTelex"
        case simpleTelex = "com.apple.inputmethod.VietnameseIM.VietnameseSimpleTelex"
        case vni = "com.apple.inputmethod.VietnameseIM.VietnameseVNI"
    }

    /// The modes that read the same keys as one of PHTV's typing methods, the
    /// closest one first.
    static func modes(forInputType inputType: Int) -> [Mode] {
        switch InputMethod.from(index: inputType) {
        case .telex: [.telex, .simpleTelex]
        case .simpleTelex1, .simpleTelex2: [.simpleTelex, .telex]
        case .vni: [.vni]
        }
    }
}

/// Reads and changes the macOS input source. TIS calls need the main thread.
@MainActor
struct PHTVInputSourceControl {
    var current: () -> PHTVInputSourceDescriptor?
    /// The plain Latin layout used last (ABC, U.S., …), if it is turned on.
    var latinLayout: () -> PHTVInputSourceDescriptor?
    /// Selects a source that is turned on; false when macOS refuses.
    var select: (_ identifier: String) -> Bool
    /// The other Vietnamese input methods the user has turned on.
    var enabledVietnameseInputMethods: () -> [PHTVInputSourceDescriptor]
    var isEnabled: (_ identifier: String) -> Bool
    /// Turns a source on or off, like the list in System Settings.
    var setEnabled: (_ identifier: String, _ isEnabled: Bool) -> Bool
    /// Whether the letters of this layout sit where the U.S. keyboard has them.
    var hasUSLetters: (_ identifier: String) -> Bool

    static let system = PHTVInputSourceControl(
        current: {
            TISCopyCurrentKeyboardInputSource()?.takeRetainedValue().phtvDescriptor
        },
        latinLayout: {
            let lastUsed = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue()
            if let lastUsed, lastUsed.phtvFlag(kTISPropertyInputSourceIsEnabled) {
                return lastUsed.phtvDescriptor
            }
            return enabledSources().first {
                $0.phtvFlag(kTISPropertyInputSourceIsASCIICapable) &&
                    $0.phtvDescriptor?.isInputMethod == false
            }?.phtvDescriptor
        },
        select: { identifier in
            guard let source = enabledSources().first(where: { $0.phtvDescriptor?.identifier == identifier }) else {
                return false
            }
            return TISSelectInputSource(source) == noErr
        },
        enabledVietnameseInputMethods: {
            // Leaves out the entry that only groups Telex, VNI and the others.
            enabledSources()
                .filter { $0.phtvFlag(kTISPropertyInputSourceIsSelectCapable) }
                .compactMap(\.phtvDescriptor)
                .filter(\.composesVietnamese)
        },
        isEnabled: { identifier in
            installedSource(identifier)?.phtvFlag(kTISPropertyInputSourceIsEnabled) ?? false
        },
        setEnabled: { identifier, isEnabled in
            guard let source = installedSource(identifier) else { return false }
            return (isEnabled ? TISEnableInputSource(source) : TISDisableInputSource(source)) == noErr
        },
        hasUSLetters: { identifier in
            installedSource(identifier)?.phtvHasUSLetters ?? false
        })

    private static func enabledSources() -> [TISInputSource] {
        TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] ?? []
    }

    private static func installedSource(_ identifier: String) -> TISInputSource? {
        let filter = [kTISPropertyInputSourceID as String: identifier] as CFDictionary
        return (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource])?.first
    }
}

extension TISInputSource {
    func phtvProperty(_ key: CFString) -> AnyObject? {
        guard let value = TISGetInputSourceProperty(self, key) else { return nil }
        return Unmanaged<AnyObject>.fromOpaque(value).takeUnretainedValue()
    }

    func phtvFlag(_ key: CFString) -> Bool {
        (phtvProperty(key) as? NSNumber)?.boolValue ?? false
    }

    var phtvDescriptor: PHTVInputSourceDescriptor? {
        guard let identifier = phtvProperty(kTISPropertyInputSourceID) as? String else { return nil }
        let type = phtvProperty(kTISPropertyInputSourceType) as? String
        return PHTVInputSourceDescriptor(
            identifier: identifier,
            name: phtvProperty(kTISPropertyLocalizedName) as? String ?? identifier,
            primaryLanguage: (phtvProperty(kTISPropertyInputSourceLanguages) as? [String])?.first,
            isInputMethod: type != kTISTypeKeyboardLayout as String)
    }

    /// The keys Vietnamese is typed with: a to z, and the digits for VNI.
    private static let usKeys: [(code: UInt16, character: Character)] = [
        (0, "a"), (11, "b"), (8, "c"), (2, "d"), (14, "e"), (3, "f"), (5, "g"), (4, "h"), (34, "i"),
        (38, "j"), (40, "k"), (37, "l"), (46, "m"), (45, "n"), (31, "o"), (35, "p"), (12, "q"), (15, "r"),
        (1, "s"), (17, "t"), (32, "u"), (9, "v"), (13, "w"), (7, "x"), (16, "y"), (6, "z"),
        (18, "1"), (19, "2"), (20, "3"), (21, "4"), (23, "5"), (22, "6"), (26, "7"), (28, "8"), (25, "9"), (29, "0"),
    ]

    fileprivate var phtvHasUSLetters: Bool {
        guard let data = phtvProperty(kTISPropertyUnicodeKeyLayoutData) as? Data else { return false }
        return data.withUnsafeBytes { buffer in
            guard let layout = buffer.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return false }
            return Self.usKeys.allSatisfy { key in
                var deadKeys: UInt32 = 0
                var length = 0
                var characters = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(
                    layout, key.code, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
                    OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, characters.count, &length, &characters)
                return status == noErr && String(utf16CodeUnits: characters, count: length) == String(key.character)
            }
        }
    }
}
