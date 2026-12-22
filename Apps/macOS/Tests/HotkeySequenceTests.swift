import Carbon
import CoreGraphics
import XCTest
@testable import PHTV

/// Presses whole key combinations, the way they arrive from the keyboard, and
/// checks when PHTV takes one for its own shortcut.
@MainActor
final class HotkeySequenceTests: XCTestCase {
    private enum Key: UInt16 {
        case control = 59, shift = 56, option = 58, command = 55, rightCommand = 54, capsLock = 57, fn = 63

        var flags: UInt64 {
            switch self {
            case .control: CGEventFlags.maskControl.rawValue | 0x0001
            case .shift: CGEventFlags.maskShift.rawValue | 0x0002
            case .option: CGEventFlags.maskAlternate.rawValue | 0x0020
            case .command: CGEventFlags.maskCommand.rawValue | 0x0008
            case .rightCommand: CGEventFlags.maskCommand.rawValue | 0x0010
            case .capsLock: CGEventFlags.maskAlphaShift.rawValue
            case .fn: CGEventFlags.maskSecondaryFn.rawValue
            }
        }
    }

    private static let controlShift = Int32(0x09FE)
    private static let rightCommandAlone = Int32(0x0020_04FE)
    private static let none = Int32(bitPattern: 0xFE00_00FE)

    private var held: Set<Key> = []
    private var restore: [() -> Void] = []

    override func setUp() async throws {
        try await super.setUp()
        typealias Runtime = PHTVEngineRuntimeFacade
        let settings = PHTVEngineRuntimeFacade.eventDispatchSettingsSnapshot()
        restore = [
            { Runtime.setCurrentLanguage(settings.language) },
            { Runtime.setSwitchKeyStatus(settings.switchKeyStatus) },
            { Runtime.setSwitchKey2Status(settings.switchKey2Status) },
            { Runtime.setPauseKeyEnabled(settings.pauseKeyEnabled) },
            { Runtime.setPauseKey(settings.pauseKey) },
            { Runtime.setRestoreOnEscape(settings.restoreOnEscape) },
            { Runtime.setCustomEscapeKey(settings.customEscapeKey) },
            {
                Runtime.setEmojiHotkeySettings(
                    settings.enableEmojiHotkey, settings.emojiHotkeyModifiers, settings.emojiHotkeyKeyCode)
            },
        ]
        Runtime.setCurrentLanguage(0)
        Runtime.setSwitchKeyStatus(Self.controlShift)
        Runtime.setSwitchKey2Status(Self.none)
        Runtime.setPauseKeyEnabled(0)
        Runtime.setRestoreOnEscape(0)
        Runtime.setEmojiHotkeySettings(0, 0, 0)
        PHTVModifierRuntimeStateService.resetTransientHotkeyState(savedLanguage: 1)
        held = []
    }

    override func tearDown() async throws {
        // A shortcut that fired switches the language on the next turn of the
        // main actor. Let it, then put the settings back.
        for _ in 0..<20 { await Task.yield() }
        restore.forEach { $0() }
        PHTVModifierRuntimeStateService.resetTransientHotkeyState(savedLanguage: 1)
        try await super.tearDown()
    }

    // MARK: - Keys

    private var flags: UInt64 {
        held.reduce(CGEventFlags.maskNonCoalesced.rawValue) { $0 | $1.flags }
    }

    @discardableResult
    private func send(_ type: CGEventType, _ keyCode: UInt16, isRepeat: Bool = false) -> Bool {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: type != .keyUp)!
        event.flags = CGEventFlags(rawValue: flags)
        event.setIntegerValueField(.eventSourceUserData, value: 0)
        event.setIntegerValueField(.keyboardEventAutorepeat, value: isRepeat ? 1 : 0)
        return PHTVEventCallbackService.handle(
            proxy: OpaquePointer(bitPattern: 1)!, type: type, event: event, refcon: nil) != nil
    }

    private func press(_ key: Key) {
        held.insert(key)
        send(.flagsChanged, key.rawValue)
    }

    /// Whether letting go of the key switched the language.
    private func release(_ key: Key) -> Bool {
        held.remove(key)
        send(.flagsChanged, key.rawValue)
        return PHTVModifierRuntimeStateService.hasJustUsedHotKeyValue()
    }

    private func tap(_ keyCode: Int) {
        send(.keyDown, UInt16(keyCode))
        send(.keyUp, UInt16(keyCode))
    }

    // MARK: - Modifiers alone

    func testControlShiftSwitchesWhicheverIsReleasedFirst() {
        for (first, second) in [(Key.control, Key.shift), (.shift, .control)] {
            press(.control)
            press(.shift)
            XCTAssertTrue(release(first))
            XCTAssertFalse(release(second))
        }
    }

    func testCapsLockDoesNotMatter() {
        press(.capsLock)
        press(.control)
        press(.shift)
        XCTAssertTrue(release(.shift))
        XCTAssertFalse(release(.control))
        XCTAssertFalse(release(.capsLock))
    }

    func testAKeyReportedTwiceIsPressedOnce() {
        press(.control)
        press(.shift)
        send(.flagsChanged, Key.shift.rawValue)
        XCTAssertTrue(release(.shift))
        XCTAssertFalse(release(.control))
    }

    /// Command is let go first: Control and Shift are still down, but only
    /// because they belonged to the screenshot.
    func testAShortcutOfAnotherAppNeverSwitches() {
        let keys: Set<Key> = [.control, .shift, .command]
        for first in keys {
            for second in keys.subtracting([first]) {
                let third = keys.subtracting([first, second]).first!
                press(.control)
                press(.shift)
                press(.command)
                tap(kVK_ANSI_4)
                XCTAssertFalse(release(first), "\(first) first")
                XCTAssertFalse(release(second), "\(first), \(second)")
                XCTAssertFalse(release(third), "\(first), \(second), \(third)")
            }
        }
    }

    func testASingleModifierSwitchesAfterItWasUsedInAShortcut() {
        // Both ways a single modifier can be stored.
        for shortcut in [Self.rightCommandAlone, Int32(kVK_RightCommand)] {
            PHTVEngineRuntimeFacade.setSwitchKeyStatus(shortcut)
            press(.rightCommand)
            XCTAssertTrue(release(.rightCommand))

            press(.rightCommand)
            tap(kVK_ANSI_C)
            XCTAssertFalse(release(.rightCommand))

            press(.rightCommand)
            XCTAssertTrue(release(.rightCommand), "the shortcut before must not use up the next press")

            press(.rightCommand)
            press(.shift)
            XCTAssertFalse(release(.shift))
            XCTAssertFalse(release(.rightCommand))

            press(.rightCommand)
            XCTAssertTrue(release(.rightCommand), "nor must another modifier")
        }
    }

    func testASingleModifierIsNotTakenFromALargerShortcut() {
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Int32(0x01FE))
        press(.control)
        press(.shift)
        tap(kVK_ANSI_T)
        XCTAssertFalse(release(.shift))
        XCTAssertFalse(release(.control))
        press(.control)
        XCTAssertTrue(release(.control))
    }

    // MARK: - Modifiers with a key

    /// Control-A, because A is key 0.
    func testAShortcutWithAKeyWaitsForThatKey() {
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Int32(0x0100))
        press(.control)
        XCTAssertFalse(release(.control))
        press(.control)
        XCTAssertFalse(send(.keyDown, UInt16(kVK_ANSI_A)), "the app must not get the key")
        XCTAssertFalse(release(.control))
    }

    func testHoldingAShortcutSwitchesOnce() async {
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Int32(0x0100 | kVK_Space))
        press(.control)
        for _ in 0..<5 {
            XCTAssertFalse(send(.keyDown, UInt16(kVK_Space), isRepeat: true), "the app must not get the key")
        }
        for _ in 0..<20 { await Task.yield() }
        XCTAssertEqual(PHTVEngineRuntimeFacade.currentLanguage(), 0)
    }

    // MARK: - Pause key

    func testVietnameseComesBackAfterTypingWithThePauseKey() {
        PHTVEngineRuntimeFacade.setCurrentLanguage(1)
        PHTVEngineRuntimeFacade.setPauseKeyEnabled(1)
        PHTVEngineRuntimeFacade.setPauseKey(58)
        press(.option)
        XCTAssertEqual(PHTVEngineRuntimeFacade.currentLanguage(), 0)
        tap(kVK_ANSI_A)
        tap(kVK_ANSI_S)
        XCTAssertEqual(PHTVEngineRuntimeFacade.currentLanguage(), 0)
        _ = release(.option)
        XCTAssertEqual(PHTVEngineRuntimeFacade.currentLanguage(), 1)
        XCTAssertFalse(PHTVModifierRuntimeStateService.pausePressedValue())
    }
}
