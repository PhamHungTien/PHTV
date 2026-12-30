//
//  PHTVHotkey.swift
//  PHTV
//
//  The shortcuts of PHTV: how the settings keep them, and when one is pressed.
//  Only values, so that tests can press every combination.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import CoreGraphics

/// What a shortcut of PHTV does.
enum PHTVHotkeyAction: Equatable {
    case switchLanguage
    case convertClipboard
    case openPicker
}

// MARK: - Modifiers

/// Control, Option, Command, Shift and Fn. The flags of an event say that one
/// is down, and with two more bits which of the two keys it is.
enum PHTVModifier: CaseIterable {
    case control, option, command, shift, fn

    init?(keyCode: UInt16) {
        switch keyCode {
        case KeyCode.leftControl, KeyCode.rightControl: self = .control
        case KeyCode.leftOption, KeyCode.rightOption: self = .option
        case KeyCode.leftCommand, KeyCode.rightCommand: self = .command
        case KeyCode.leftShift, KeyCode.rightShift: self = .shift
        case KeyCode.fn: self = .fn
        default: return nil
        }
    }

    var flag: UInt64 {
        switch self {
        case .control: CGEventFlags.maskControl.rawValue
        case .option: CGEventFlags.maskAlternate.rawValue
        case .command: CGEventFlags.maskCommand.rawValue
        case .shift: CGEventFlags.maskShift.rawValue
        case .fn: CGEventFlags.maskSecondaryFn.rawValue
        }
    }

    /// `NX_DEVICELCTLKEYMASK` and the like.
    var sides: (left: UInt64, right: UInt64) {
        switch self {
        case .control: (0x0001, 0x2000)
        case .option: (0x0020, 0x0040)
        case .command: (0x0008, 0x0010)
        case .shift: (0x0002, 0x0004)
        case .fn: (0, 0)
        }
    }

    /// The bits in a shortcut as the settings keep it.
    fileprivate var stored: (either: Int, left: Int, right: Int) {
        switch self {
        case .control: (KeyCode.controlMask, KeyCode.leftControlMask, KeyCode.rightControlMask)
        case .option: (KeyCode.optionMask, KeyCode.leftOptionMask, KeyCode.rightOptionMask)
        case .command: (KeyCode.commandMask, KeyCode.leftCommandMask, KeyCode.rightCommandMask)
        case .shift: (KeyCode.shiftMask, KeyCode.leftShiftMask, KeyCode.rightShiftMask)
        case .fn: (KeyCode.fnMask, 0, 0)
        }
    }

    func side(of keyCode: UInt16) -> UInt64 {
        [KeyCode.rightControl, KeyCode.rightOption, KeyCode.rightCommand, KeyCode.rightShift].contains(keyCode) ? sides.right : sides.left
    }

    static let allFlags = allCases.reduce(UInt64(0)) { $0 | $1.flag }
    static let allSides = allCases.reduce(UInt64(0)) { $0 | $1.sides.left | $1.sides.right }
}

extension CGEventFlags {
    /// Anything but Shift and Caps Lock: the key is a shortcut of the app, or
    /// one of those that macOS marks itself (arrows, F-keys, the number pad).
    var hasOtherModifier: Bool {
        !isDisjoint(with: [.maskCommand, .maskControl, .maskAlternate, .maskSecondaryFn, .maskNumericPad, .maskHelp])
    }

    func contains(_ modifier: PHTVModifier) -> Bool { rawValue & modifier.flag != 0 }
}

// MARK: - Shortcuts

struct PHTVHotkey: Equatable {
    /// Nil when the modifiers are pressed and let go on their own.
    let key: UInt16?
    let modifiers: UInt64
    /// Which of two keys, where the user chose one.
    let sides: UInt64

    /// - Parameter status: as the settings keep it, see `KeyCode`. Nil when no
    ///   shortcut is set.
    init?(status: Int32) {
        let bits = Int(UInt32(bitPattern: status))
        let code = UInt16(bits & KeyCode.keyMask)
        var modifiers: UInt64 = 0, sides: UInt64 = 0
        for modifier in PHTVModifier.allCases where bits & modifier.stored.either != 0 {
            modifiers |= modifier.flag
            if bits & modifier.stored.left != 0 { sides |= modifier.sides.left }
            if bits & modifier.stored.right != 0 { sides |= modifier.sides.right }
        }
        if modifiers == 0, let modifier = PHTVModifier(keyCode: code) {
            // How a single modifier was kept before.
            self.init(key: nil, modifiers: modifier.flag, sides: modifier.side(of: code))
        } else {
            self.init(key: code == KeyCode.noKey ? nil : code, modifiers: modifiers, sides: sides)
        }
    }

    /// - Parameter modifiers: the flags of an `NSEvent`, which are those of a
    ///   `CGEvent`.
    init?(pickerKeyCode: Int32, modifiers: Int32) {
        let flags = UInt64(UInt32(bitPattern: modifiers)), code = UInt16(truncatingIfNeeded: pickerKeyCode)
        guard flags & PHTVModifier.allFlags != 0 else { return nil }
        let isAlone = code & UInt16(KeyCode.keyMask) == KeyCode.noKey
        // With a key either side will do, as it always did.
        self.init(key: isAlone ? nil : code, modifiers: flags, sides: isAlone ? flags : 0)
    }

    private init?(key: UInt16?, modifiers: UInt64, sides: UInt64) {
        guard key != nil || modifiers & PHTVModifier.allFlags != 0 else { return nil }
        self.key = key
        self.modifiers = modifiers & PHTVModifier.allFlags
        self.sides = sides & PHTVModifier.allSides
    }

    /// Whether these modifiers are down, and no other.
    private func matches(_ flags: UInt64, ignoringFn: Bool = false) -> Bool {
        let ignored = ignoringFn ? PHTVModifier.fn.flag : 0
        guard flags & PHTVModifier.allFlags | ignored == modifiers | ignored else { return false }
        return PHTVModifier.allCases.allSatisfy { modifier in
            let either = modifier.sides.left | modifier.sides.right
            return sides & either == 0 || flags & either == sides & either
        }
    }

    /// The key went down.
    func isPressed(key code: UInt16, flags: CGEventFlags) -> Bool {
        key == code && matches(flags.rawValue, ignoringFn: Self.keysWithFn.contains(code))
    }

    /// - Parameter released: from `PHTVModifierPresses`.
    func isPressed(released: UInt64) -> Bool { key == nil && matches(released) }

    /// macOS says that Fn is down for these, whether it is or not.
    private static let keysWithFn: Set<UInt16> = [
        // F1 to F20
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
        // Help, Home, Page Up, forward delete, End, Page Down and the arrows
        114, 115, 116, 117, 119, 121, 123, 124, 125, 126,
    ]
}

// MARK: - Modifiers on their own

/// Tells modifiers pressed and let go on their own from those that belonged to
/// a shortcut of an app.
struct PHTVModifierPresses {
    /// Flags and sides, as of the last modifier that went down or up.
    private var down: UInt64 = 0
    /// Nothing else was pressed since the last of them went down.
    private var isAlone = false
    /// The process it went to.
    private var target: Int32 = 0

    /// One of the modifiers changed.
    /// - Returns: all that were down when the first of them was let go, or 0
    ///   when one went down or something else was pressed with them.
    mutating func change(key code: UInt16, flags: CGEventFlags, in target: Int32 = 0) -> UInt64 {
        let modifier = PHTVModifier(keyCode: code)
        var now = flags.rawValue & (PHTVModifier.allFlags | PHTVModifier.allSides)
        let isRelease: Bool
        if let modifier {
            // With both Shift keys down the flag stays when one is let go.
            // Events of other programs may not say which side it is.
            let sides = modifier.sides.left | modifier.sides.right, own = modifier.side(of: code)
            isRelease = now & (now & sides != 0 ? own : modifier.flag) == 0
            if !isRelease { now |= own }
        } else {
            isRelease = down & ~now != 0
        }
        guard !isRelease else {
            defer { (down, isAlone) = (now, false) }
            // What brought another app to the front was a shortcut too.
            return isAlone && target == self.target ? down : 0
        }
        // A key that is reported down a second time is not a new press.
        if now != down { (down, isAlone, self.target) = (now, true, target) }
        return 0
    }

    /// Another key or a click.
    mutating func interrupt() { isAlone = false }
}
