//
//  PHTVSharedEngine.swift
//  PHTV
//
//  The one engine that types for the user. Keys arrive on the thread of the
//  event tap while the app changes things on the main one, so everything goes
//  through a lock.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

private final class SharedEngine: @unchecked Sendable {
    private let lock = NSLock()
    private let engine = PHTVVietnameseEngine()

    func use<T>(_ body: (PHTVVietnameseEngine) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(engine)
    }
}

private let shared = SharedEngine()

// MARK: - Keys

/// - Parameter capsStatus: 1 with Shift, 2 with Caps Lock.
func engineHandleEvent(_ event: VKeyEvent, _ state: VKeyEventState, _ data: UInt16, _ capsStatus: UInt8, _ otherControlKey: Int32) {
    shared.use { $0.vKeyHandleEvent(event: event, state: state, data: data, capsStatus: capsStatus, otherControlKey: otherControlKey != 0) }
}

/// English only expands shortcuts.
func engineHandleEnglishMode(_ state: VKeyEventState, _ data: UInt16, _ isCaps: Bool, _ otherControlKey: Bool) {
    shared.use { $0.vEnglishMode(state: state, data: data, isCaps: isCaps, otherControlKey: otherControlKey) }
}

/// Whether the word could become a Text Replacement of macOS with this key, or
/// is one.
func engineMayBeTextReplacement(_ data: UInt16, isShifted: Bool) -> Bool {
    shared.use { $0.mayBeTextReplacement(with: data, isCaps: isShifted) }
}

/// Puts the keys in the place of the word. False when it has no marks.
func engineRestoreToRawKeys() -> Bool { shared.use { $0.restoreToRawKeys() } }

// MARK: - Sessions

func engineInitialize() { shared.use { $0.vKeyInit() } }
func engineStartNewSession() { shared.use { $0.startNewSession() } }
/// The cursor is somewhere else: nothing typed before may be changed.
func engineResetInputSession() { shared.use { $0.resetInputSession() } }
/// The same, but a sentence still begins where it did.
func engineForgetWord() {
    shared.use {
        let capitals = $0.capitals
        $0.resetInputSession()
        $0.capitals = capitals
    }
}
func enginePrimeUpperCaseFirstChar() { shared.use { $0.vPrimeUpperCaseFirstChar() } }
/// Off, or on again, for this word.
func engineTempOffSpellChecking() { shared.use { $0.vTempOffSpellChecking() } }
/// Off until the next word.
func engineTempOff() { shared.use { $0.willTempOffEngine = true } }

// MARK: - What the last key changed

/// All of it at once, so that a whole edit is sent as it was made.
struct PHTVEngineHookSnapshot {
    /// A `HookCodeState`.
    let code: Int32
    /// A `HookKeyKind`.
    let extCode: Int32
    let backspaceCount: Int32
    let newCharCount: Int32
    /// The last letter first.
    let chars: [UInt32]

    /// The letters to write, the first one first.
    var letters: [UInt32] { chars.prefix(Int(newCharCount)).reversed() }
}

func engineHookResultSnapshot() -> PHTVEngineHookSnapshot {
    shared.use {
        PHTVEngineHookSnapshot(code: $0.hCode, extCode: $0.hExt, backspaceCount: Int32($0.hBPC), newCharCount: Int32($0.hNCC), chars: $0.hData)
    }
}

/// The shortcut that was found, when the code is `replaceMacro`.
func engineMatchedMacro() -> PHTVMacroLookup.Match? { shared.use { $0.matchedMacro } }

func engineHookCode() -> Int32 { shared.use { $0.hCode } }
func engineHookBackspaceCount() -> Int32 { shared.use { Int32($0.hBPC) } }
func engineHookNewCharCount() -> Int32 { shared.use { Int32($0.hNCC) } }
func engineHookCharAt(_ index: Int32) -> UInt32 { shared.use { $0.hData.indices.contains(Int(index)) ? $0.hData[Int(index)] : 0 } }
