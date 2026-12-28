//
//  LaunchReasonTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import XCTest
@testable import PHTV

/// The window of PHTV is for whoever opens the app, not for an update or a
/// login that starts it (#248).
final class LaunchReasonTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func note(_ age: TimeInterval, showsSettings: Bool = false) -> PHTVRestartNote {
        PHTVRestartNote(date: now.addingTimeInterval(-age), showsSettings: showsSettings)
    }

    private func reason(
        note: PHTVRestartNote? = nil, isOpenedAtLogin: Bool = false, hasUpdatedItself: Bool = false
    ) -> PHTVLaunchReason {
        .resolve(note: note, isOpenedAtLogin: isOpenedAtLogin, hasUpdatedItself: hasUpdatedItself, now: now)
    }

    func testSomeoneWhoOpensPHTVSeesItsWindow() {
        XCTAssertEqual(reason(), .person)
        XCTAssertTrue(reason().showsSettings)
    }

    func testLoginShowsNoWindow() {
        XCTAssertEqual(reason(isOpenedAtLogin: true), .login)
        XCTAssertFalse(reason(isOpenedAtLogin: true).showsSettings)
        XCTAssertFalse(reason(isOpenedAtLogin: true, hasUpdatedItself: true).showsSettings)
    }

    func testUpdateShowsNoWindow() {
        XCTAssertEqual(reason(note: note(20), hasUpdatedItself: true), .restart(showsSettings: false))
        XCTAssertFalse(reason(note: note(20)).showsSettings)
    }

    func testRestartBringsBackTheWindowThatWasInUse() {
        XCTAssertTrue(reason(note: note(20, showsSettings: true), hasUpdatedItself: true).showsSettings)
    }

    func testOldNoteBelongsToARestartThatNeverHappened() {
        XCTAssertEqual(reason(note: note(PHTVRestartNote.lifetime + 1)), .person)
        XCTAssertEqual(reason(note: note(-60)), .person, "the clock was set back")
        XCTAssertEqual(reason(note: note(PHTVRestartNote.lifetime + 1, showsSettings: true), isOpenedAtLogin: true), .login)
    }

    /// PHTV 3.7.24 and older leave no note.
    func testUpdateFromAVersionWithoutNotes() {
        XCTAssertFalse(reason(hasUpdatedItself: true).showsSettings)

        func hasUpdatedItself(_ isFirstLaunch: Bool, checked age: TimeInterval?) -> Bool {
            PHTVLaunchReason.hasUpdatedItself(
                isFirstLaunchAfterUpdate: isFirstLaunch, lastUpdateCheck: age.map { now.addingTimeInterval(-$0) }, now: now)
        }
        XCTAssertTrue(hasUpdatedItself(true, checked: 40))
        XCTAssertFalse(hasUpdatedItself(false, checked: 40), "the same version, opened by hand")
        XCTAssertFalse(hasUpdatedItself(true, checked: 1800), "installed by hand")
        XCTAssertFalse(hasUpdatedItself(true, checked: nil))
        XCTAssertFalse(hasUpdatedItself(true, checked: -7200))
    }

    func testNoteIsReadOnce() throws {
        let suite = "PHTV.LaunchReasonTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertNil(PHTVRestartNote.take(from: defaults))
        PHTVRestartNote.leave(showsSettings: true, in: defaults, now: now)
        XCTAssertEqual(PHTVRestartNote.take(from: defaults), PHTVRestartNote(date: now, showsSettings: true))
        XCTAssertNil(PHTVRestartNote.take(from: defaults))
    }

    /// macOS marks the event that opens a login item.
    func testLoginEvent() {
        func event(_ id: AEEventID, marked: Bool) -> NSAppleEventDescriptor {
            let event = NSAppleEventDescriptor(
                eventClass: AEEventClass(kCoreEventClass), eventID: id, targetDescriptor: nil,
                returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
            if marked {
                event.setParam(
                    NSAppleEventDescriptor(enumCode: OSType(keyAELaunchedAsLogInItem)), forKeyword: AEKeyword(keyAEPropData))
            }
            return event
        }
        XCTAssertTrue(PHTVLaunchReason.isLoginEvent(event(kAEOpenApplication, marked: true)))
        XCTAssertFalse(PHTVLaunchReason.isLoginEvent(event(kAEOpenApplication, marked: false)))
        XCTAssertFalse(PHTVLaunchReason.isLoginEvent(event(kAEReopenApplication, marked: true)))
        XCTAssertFalse(PHTVLaunchReason.isLoginEvent(nil))
    }

    /// macOS opens the apps of the last session again without that mark.
    func testAppsOpenedAgainAfterLogin() {
        XCTAssertTrue(PHTVLaunchReason.hasJustLoggedIn(at: now.addingTimeInterval(-3), now: now))
        XCTAssertFalse(PHTVLaunchReason.hasJustLoggedIn(at: now.addingTimeInterval(-300), now: now))
        XCTAssertFalse(PHTVLaunchReason.hasJustLoggedIn(at: nil, now: now))
    }
}

/// The test host starts like any other copy of PHTV that nobody opened.
@MainActor
final class SettingsWindowTests: XCTestCase {
    func testWindowStaysClosedUntilSomeoneAsks() throws {
        guard #available(macOS 15.0, *) else { throw XCTSkip("macOS 14 opens it, and PHTV closes it at launch") }
        XCTAssertNil(SettingsWindowHelper.window)
        XCTAssertFalse(SettingsWindowHelper.isOpen)
    }

    func testPinningHiddenSettingsDoesNotPresentWindow() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 780, height: 550),
                              styleMask: [.titled, .closable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        XCTAssertFalse(window.isVisible)
        SettingsWindowHelper.applyWindowConfiguration(to: window, alwaysOnTop: true)
        XCTAssertEqual(window.level, .floating)
        XCTAssertFalse(window.isVisible)
        SettingsWindowHelper.applyWindowConfiguration(to: window, alwaysOnTop: false)
        XCTAssertEqual(window.level, .normal)
        XCTAssertFalse(window.isVisible)
    }
}
