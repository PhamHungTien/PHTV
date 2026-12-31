//
//  ShortcutRecorderTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import XCTest
@testable import PHTV

/// What the field that waits for a shortcut makes of the keys and clicks.
@MainActor
final class ShortcutRecorderTests: XCTestCase {
    private struct Recorded: Equatable {
        var keyCode: UInt16
        var modifiers: NSEvent.ModifierFlags
    }

    private var view: UnifiedHotkeyCaptureView!
    private var recorded: [Recorded] = []
    private var cancelled = 0

    override func setUp() async throws {
        try await super.setUp()
        recorded = []
        cancelled = 0
        view = UnifiedHotkeyCaptureView()
        view.onKeyPress = { [unowned self] keyCode, modifiers, _ in
            recorded.append(Recorded(keyCode: keyCode, modifiers: modifiers))
        }
        view.onCancel = { [unowned self] in cancelled += 1 }
        view.isRecording = true
    }

    override func tearDown() async throws {
        view.isRecording = false
        view = nil
        try await super.tearDown()
    }

    /// True when the event is left to the window.
    @discardableResult
    private func send(_ type: NSEvent.EventType, _ keyCode: UInt16, _ flags: NSEvent.ModifierFlags = []) throws -> Bool {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil,
            characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: keyCode))
        return view.handle(event) != nil
    }

    private func settle() async {
        for _ in 0..<5 { await Task.yield() }
    }

    func testAKeyWithItsModifiers() async throws {
        try send(.flagsChanged, KeyCode.leftControl, .control)
        try send(.flagsChanged, 56, [.control, .shift])
        XCTAssertFalse(try send(.keyDown, 6, [.control, .shift]))
        await settle()
        XCTAssertEqual(recorded, [Recorded(keyCode: 6, modifiers: [.control, .shift])])
        XCTAssertFalse(view.isRecording)
    }

    func testModifiersOnTheirOwn() async throws {
        try send(.flagsChanged, KeyCode.leftControl, .control)
        try send(.flagsChanged, 56, [.control, .shift])
        try send(.flagsChanged, 56, .control)
        try send(.flagsChanged, KeyCode.leftControl)
        await settle()
        XCTAssertEqual(recorded, [Recorded(keyCode: KeyCode.noKey, modifiers: [.control, .shift])])
    }

    /// With Caps Lock on, the shortcut was never finished, and Esc became one.
    func testCapsLockIsNoPartOfAShortcut() async throws {
        try send(.flagsChanged, KeyCode.leftControl, [.capsLock, .control])
        try send(.flagsChanged, 56, [.capsLock, .control, .shift])
        try send(.flagsChanged, 56, [.capsLock, .control])
        try send(.flagsChanged, KeyCode.leftControl, .capsLock)
        await settle()
        XCTAssertEqual(recorded, [Recorded(keyCode: KeyCode.noKey, modifiers: [.control, .shift])])

        view.isRecording = true
        try send(.keyDown, KeyCode.escape, .capsLock)
        await settle()
        XCTAssertEqual(recorded.count, 1)
        XCTAssertEqual(cancelled, 1)
    }

    /// Turned on and off again, it used to take away the shortcut that was set.
    func testPressingCapsLockChangesNothing() async throws {
        XCTAssertTrue(try send(.flagsChanged, 57, .capsLock))
        XCTAssertTrue(try send(.flagsChanged, 57))
        await settle()
        XCTAssertTrue(recorded.isEmpty)
        XCTAssertTrue(view.isRecording)
    }

    func testEscapeKeepsTheShortcutThatWasSet() async throws {
        XCTAssertFalse(try send(.keyDown, KeyCode.escape))
        await settle()
        XCTAssertTrue(recorded.isEmpty)
        XCTAssertEqual(cancelled, 1)
    }

    /// It went on waiting, and the next letter typed anywhere in Settings
    /// became the shortcut.
    func testAClickSomewhereElseStopsWaiting() async throws {
        let click = try XCTUnwrap(NSEvent.mouseEvent(
            with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        XCTAssertNotNil(view.handle(click), "The click still reaches what was clicked")
        await settle()
        XCTAssertEqual(cancelled, 1)
        XCTAssertTrue(try send(.keyDown, 0))
        await settle()
        XCTAssertTrue(recorded.isEmpty)
    }

    func testLeavingTheWindowStopsWaiting() async throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
                              styleMask: .titled, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = view
        XCTAssertTrue(view.isRecording)
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
        await settle()
        XCTAssertFalse(view.isRecording)
        XCTAssertEqual(cancelled, 1)
        window.contentView = nil
    }
}
