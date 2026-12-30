import Carbon
import CoreGraphics
import os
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
    private let actions = OSAllocatedUnfairLock<[PHTVHotkeyAction]>(initialState: [])
    /// What reached the app.
    private var events: [CGEvent] = []

    override func setUp() async throws {
        try await super.setUp()
        typealias Runtime = PHTVEngineRuntimeFacade
        let settings = PHTVEngineRuntimeFacade.settings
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
        let actions = actions
        actions.withLock { $0 = [] }
        PHTVRuntimeUIBridgeService.testReceiver.withLock { $0 = { action in actions.withLock { $0.append(action) } } }
        PHTVEventCallbackService.interruptModifiers()
        held = []
        events = []
    }

    override func tearDown() async throws {
        PHTVRuntimeUIBridgeService.testReceiver.withLock { $0 = nil }
        restore.forEach { $0() }
        try await super.tearDown()
    }

    // MARK: - Keys

    private var flags: UInt64 {
        held.reduce(CGEventFlags.maskNonCoalesced.rawValue) { $0 | $1.flags }
    }

    /// Returns false when the app does not get the event.
    @discardableResult
    private func send(_ type: CGEventType, _ keyCode: UInt16, isRepeat: Bool = false, target: Int64 = 0) -> Bool {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: type != .keyUp)!
        event.flags = CGEventFlags(rawValue: flags)
        event.setIntegerValueField(.eventSourceUserData, value: 0)
        event.setIntegerValueField(.eventSourceUnixProcessID, value: 0)
        event.setIntegerValueField(.keyboardEventAutorepeat, value: isRepeat ? 1 : 0)
        event.setIntegerValueField(.eventTargetUnixProcessID, value: target)
        let passes = PHTVEventCallbackService.handle(
            proxy: OpaquePointer(bitPattern: 1)!, type: type, event: event, refcon: nil) != nil
        if passes { events.append(event) }
        return passes
    }

    private func press(_ key: Key, target: Int64 = 0) {
        held.insert(key)
        XCTAssertTrue(send(.flagsChanged, key.rawValue, target: target))
    }

    /// What letting go of the key did. The app must see it in any case, or the
    /// modifier stays down there.
    private func release(_ key: Key, target: Int64 = 0) -> PHTVHotkeyAction? {
        held.remove(key)
        actions.withLock { $0 = [] }
        XCTAssertTrue(send(.flagsChanged, key.rawValue, target: target))
        return actions.withLock { $0.first }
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
            XCTAssertEqual(release(first), .switchLanguage)
            XCTAssertNil(release(second))
        }
    }

    func testCapsLockDoesNotMatter() {
        press(.capsLock)
        press(.control)
        press(.shift)
        XCTAssertEqual(release(.shift), .switchLanguage)
        XCTAssertNil(release(.control))
        XCTAssertNil(release(.capsLock))
    }

    func testAKeyReportedTwiceIsPressedOnce() {
        press(.control)
        press(.shift)
        send(.flagsChanged, Key.shift.rawValue)
        XCTAssertEqual(release(.shift), .switchLanguage)
        XCTAssertNil(release(.control))
        // Neither does the second report make a new press after a key.
        press(.control)
        press(.shift)
        tap(kVK_ANSI_T)
        send(.flagsChanged, Key.shift.rawValue)
        XCTAssertNil(release(.shift))
        XCTAssertNil(release(.control))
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
                XCTAssertNil(release(first), "\(first) first")
                XCTAssertNil(release(second), "\(first), \(second)")
                XCTAssertNil(release(third), "\(first), \(second), \(third)")
            }
        }
    }

    func testASingleModifierSwitchesAfterItWasUsedInAShortcut() {
        // Both ways a single modifier can be stored.
        for shortcut in [Self.rightCommandAlone, Int32(kVK_RightCommand)] {
            PHTVEngineRuntimeFacade.setSwitchKeyStatus(shortcut)
            press(.rightCommand)
            XCTAssertEqual(release(.rightCommand), .switchLanguage)

            press(.rightCommand)
            tap(kVK_ANSI_C)
            XCTAssertNil(release(.rightCommand))

            press(.rightCommand)
            XCTAssertEqual(release(.rightCommand), .switchLanguage, "the shortcut before must not use up the next press")

            press(.rightCommand)
            press(.shift)
            XCTAssertNil(release(.shift))
            XCTAssertNil(release(.rightCommand))

            press(.rightCommand)
            XCTAssertEqual(release(.rightCommand), .switchLanguage, "nor must another modifier")

            // The other one, or both.
            press(.command)
            XCTAssertNil(release(.command))
            press(.command)
            press(.rightCommand)
            XCTAssertNil(release(.command))
            XCTAssertNil(release(.rightCommand))
        }
    }

    func testASingleModifierIsNotTakenFromALargerShortcut() {
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Int32(0x01FE))
        press(.control)
        press(.shift)
        tap(kVK_ANSI_T)
        XCTAssertNil(release(.shift))
        XCTAssertNil(release(.control))
        press(.control)
        XCTAssertEqual(release(.control), .switchLanguage)
    }

    func testAClickOrAnotherAppInBetweenIsNoShortcut() {
        press(.control)
        press(.shift)
        PHTVEventCallbackService.interruptModifiers()
        XCTAssertNil(release(.shift))
        XCTAssertNil(release(.control))

        press(.control, target: 4_100_001)
        press(.shift, target: 4_100_001)
        XCTAssertNil(release(.shift, target: 4_100_002))
        XCTAssertNil(release(.control, target: 4_100_002))
    }

    /// The word typed last gets a new session while the keys are down, which
    /// says nothing about them.
    func testANewWordDoesNotUndoAShortcut() {
        press(.control)
        press(.shift)
        PHTVEngineSessionService.requestNewSessionInternal(allowUppercasePrime: false)
        XCTAssertEqual(release(.shift), .switchLanguage)
        XCTAssertNil(release(.control))
    }

    /// Secure Input swallows keys: PHTV may never see one go up.
    func testAReleaseNobodySawDoesNoHarm() {
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Int32(0x0100 | kVK_Space))
        press(.control)
        held = []
        XCTAssertTrue(send(.keyDown, UInt16(kVK_Space)), "a plain space is no shortcut")
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Self.controlShift)
        press(.control)
        held = []
        press(.shift)
        XCTAssertNil(release(.shift))
        press(.control)
        press(.shift)
        XCTAssertEqual(release(.shift), .switchLanguage)
    }

    func testThePickerOpensWithTheChosenSideOnly() {
        // Recorded as "Right Command" alone.
        PHTVEngineRuntimeFacade.setEmojiHotkeySettings(1, Int32(CGEventFlags.maskCommand.rawValue | 0x0010), Int32(KeyCode.noKey))
        press(.rightCommand)
        XCTAssertEqual(release(.rightCommand), .openPicker)
        press(.command)
        XCTAssertNil(release(.command))
        // Fn has one side.
        PHTVEngineRuntimeFacade.setEmojiHotkeySettings(1, Int32(CGEventFlags.maskSecondaryFn.rawValue), Int32(KeyCode.noKey))
        press(.fn)
        send(.keyDown, KeyCode.globe)
        XCTAssertEqual(release(.fn), .openPicker)
        press(.fn)
        tap(kVK_UpArrow)
        XCTAssertNil(release(.fn))
    }

    // MARK: - Modifiers with a key

    /// Control-A, because A is key 0.
    func testAShortcutWithAKeyWaitsForThatKey() {
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Int32(0x0100))
        press(.control)
        XCTAssertNil(release(.control))
        press(.control)
        XCTAssertFalse(send(.keyDown, UInt16(kVK_ANSI_A)), "the app must not get the key")
        XCTAssertEqual(actions.withLock { $0 }, [.switchLanguage])
        XCTAssertNil(release(.control))
        press(.control)
        press(.shift)
        XCTAssertTrue(send(.keyDown, UInt16(kVK_ANSI_A)), "Control-Shift-A is another shortcut")
        XCTAssertNil(release(.shift))
        XCTAssertNil(release(.control))
    }

    func testHoldingAShortcutSwitchesOnce() {
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Int32(0x0100 | kVK_Space))
        press(.control)
        for isRepeat in [false, true, true, true] {
            XCTAssertFalse(send(.keyDown, UInt16(kVK_Space), isRepeat: isRepeat), "the app must not get the key")
        }
        XCTAssertEqual(actions.withLock { $0 }, [.switchLanguage])
        XCTAssertNil(release(.control))
    }

    /// macOS marks F-keys and arrows with Fn, whether it is down or not.
    func testFKeysNeedNoFn() {
        PHTVEngineRuntimeFacade.setEmojiHotkeySettings(1, Int32(CGEventFlags.maskCommand.rawValue), Int32(kVK_ANSI_E))
        for stored in [Int32(kVK_F12), Int32(0x1000 | kVK_F12)] {
            PHTVEngineRuntimeFacade.setSwitchKeyStatus(stored)
            for down in [[], [Key.fn]] {
                held = Set(down)
                actions.withLock { $0 = [] }
                XCTAssertFalse(send(.keyDown, UInt16(kVK_F12)))
                XCTAssertEqual(actions.withLock { $0 }, [.switchLanguage])
            }
        }
        held = [.rightCommand]
        XCTAssertFalse(send(.keyDown, UInt16(kVK_ANSI_E)))
        XCTAssertEqual(actions.withLock { $0.last }, .openPicker)
        held = [.command, .option]
        XCTAssertTrue(send(.keyDown, UInt16(kVK_ANSI_E)))
    }

    func testNoShortcutIsSet() {
        XCTAssertNil(PHTVHotkey(status: Self.none))
        XCTAssertNil(PHTVHotkey(status: Int32(KeyCode.noKey)))
        XCTAssertNil(PHTVHotkey(pickerKeyCode: Int32(kVK_ANSI_E), modifiers: 0))
        PHTVEngineRuntimeFacade.setSwitchKeyStatus(Self.none)
        press(.control)
        press(.shift)
        XCTAssertNil(release(.control))
        XCTAssertNil(release(.shift))
    }

    // MARK: - Pause key

    /// The modifiers the app gets with a key.
    private func flags(of keyCode: Int) -> CGEventFlags {
        events = []
        tap(keyCode)
        return events.first?.flags ?? []
    }

    func testThePauseKeyWritesPlainLetters() {
        PHTVEngineRuntimeFacade.setCurrentLanguage(1)
        PHTVEngineRuntimeFacade.setPauseKeyEnabled(1)
        PHTVEngineRuntimeFacade.setPauseKey(Int32(KeyCode.leftOption))
        press(.option)
        XCTAssertFalse(flags(of: kVK_ANSI_A).contains(.maskAlternate), "Option-A would write å")
        press(.shift)
        let capital = flags(of: kVK_ANSI_P)
        XCTAssertTrue(capital.contains(.maskShift))
        XCTAssertFalse(capital.contains(.maskAlternate), "Option-Shift-P would write ∏")
        XCTAssertNil(release(.shift))
        // These are shortcuts: a word to the left, a whole word away.
        XCTAssertTrue(flags(of: kVK_LeftArrow).contains(.maskAlternate))
        XCTAssertTrue(flags(of: kVK_Delete).contains(.maskAlternate))
        press(.command)
        XCTAssertTrue(flags(of: kVK_ANSI_V).contains(.maskAlternate))
        XCTAssertNil(release(.command))
        XCTAssertNil(release(.option))
        XCTAssertEqual(PHTVEngineRuntimeFacade.currentLanguage(), 1)
    }
}
