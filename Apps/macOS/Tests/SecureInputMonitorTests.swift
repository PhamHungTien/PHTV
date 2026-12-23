//
//  SecureInputMonitorTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class SecureInputMonitorTests: VietnameseInterfaceTestCase {
    private func held(by pid: pid_t?, _ name: String?) -> PHTVSecureInputService.Status {
        PHTVSecureInputService.Status(isEnabled: true, ownerPID: pid, ownerName: name)
    }
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    /// Issue #246 follow-up: Chrome holds Secure Input from the background
    /// and typing fails in Edge, Terminal and Finder. The menu names Chrome
    /// and offers to quit it, whichever app is in front.
    func testBackgroundHolderIsNamedWhereverTypingFails() {
        var tracker = PHTVSecureInputTracker()
        let chrome = held(by: 40109, "Google Chrome")
        XCTAssertEqual(
            tracker.observe(chrome, frontmostPID: 40109, frontmostName: "Google Chrome", at: start),
            ["on, held by Google Chrome (pid 40109), front: Google Chrome (pid 40109)"])
        _ = tracker.observe(chrome, frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(40))
        XCTAssertEqual(
            tracker.observe(chrome, frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(42)),
            ["keys typed in Microsoft Edge (pid 647) do not reach PHTV"])
        _ = tracker.observe(chrome, frontmostPID: 10874, frontmostName: "Terminal", keys: .missedTap, at: at(60))
        _ = tracker.observe(chrome, frontmostPID: 10874, frontmostName: "Terminal", keys: .missedTap, at: at(62))

        XCTAssertTrue(tracker.needsAttention(at: at(62), frontmostPID: 10874))
        let warning = tracker.warning(at: at(125), frontmostPID: 10874)
        XCTAssertEqual(warning?.title, "Google Chrome đang chặn bộ gõ")
        XCTAssertEqual(warning?.hint,
                       "Google Chrome (chạy nền) giữ Nhập liệu bảo mật nên mọi ứng dụng đều không gõ được tiếng Việt. Thoát hẳn Google Chrome (⌘Q) để gõ lại.")
        XCTAssertEqual(warning?.quitTargetPID, 40109)
        XCTAssertEqual(warning?.switchTargetPID, 40109)
        XCTAssertEqual(
            tracker.reportDescription(at: at(125)),
            "⚠️ On for 2m 5s, held by Google Chrome (pid 40109), started with Google Chrome (pid 40109) in front; keys blocked in Microsoft Edge (pid 647), Terminal (pid 10874)")

        XCTAssertEqual(
            tracker.observe(.disabled, frontmostPID: 10874, frontmostName: "Terminal", at: at(130)),
            ["off after 2m 10s; keys were blocked in Microsoft Edge (pid 647), Terminal (pid 10874)"])
    }

    /// A password field in the app in front: nothing for the first seconds,
    /// then the hint points at the password field.
    func testHolderInFrontWithAPasswordField() {
        var tracker = PHTVSecureInputTracker()
        let edge = held(by: 647, "Microsoft Edge")
        _ = tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", at: start)
        XCTAssertFalse(tracker.needsAttention(at: at(8), frontmostPID: 647))
        XCTAssertNil(tracker.warning(at: at(8), frontmostPID: 647))
        // Long enough to be stuck: offer to quit.
        let warning = tracker.warning(at: at(30), frontmostPID: 647)
        XCTAssertEqual(warning?.title, "Microsoft Edge đang chặn bộ gõ")
        XCTAssertTrue(warning?.hint.hasPrefix("Thường do ô mật khẩu") == true)
        XCTAssertEqual(warning?.quitTargetPID, 647)
        XCTAssertNil(warning?.switchTargetPID)
        // loginwindow and other system holders are never offered to quit.
        XCTAssertNil(tracker.warning(at: at(30), frontmostPID: 647, holderIsQuittable: false)?.quitTargetPID)
    }

    /// A game, the sign-in screen or Linux in a virtual machine: the machine's
    /// window keeps the keys on purpose, for as long as it takes.
    func testVirtualMachineThatKeepsTheKeysIsNoProblem() {
        var tracker = PHTVSecureInputTracker()
        var winport = held(by: 810, "Winport")
        winport.isDeliberate = true
        _ = tracker.observe(winport, frontmostPID: 810, frontmostName: "Winport", at: start)
        XCTAssertFalse(tracker.needsAttention(at: at(600), frontmostPID: 810))
        let warning = tracker.warning(at: at(600), frontmostPID: 810)
        XCTAssertEqual(warning?.title, "Winport đang nhận phím trực tiếp")
        XCTAssertNil(warning?.quitTargetPID)
        XCTAssertNil(warning?.switchTargetPID)
        // Another app that takes over is a problem again.
        _ = tracker.observe(held(by: 610, "Google Chrome"), frontmostPID: 610, frontmostName: "Google Chrome", at: at(601))
        XCTAssertTrue(tracker.needsAttention(at: at(620), frontmostPID: 610))
        XCTAssertEqual(tracker.warning(at: at(620), frontmostPID: 610)?.title, "Google Chrome đang chặn bộ gõ")
    }

    /// The registry can change its mind; a new holder is logged once.
    func testHolderChangeIsLogged() {
        var tracker = PHTVSecureInputTracker()
        _ = tracker.observe(held(by: 610, "Google Chrome"), frontmostPID: 610, frontmostName: "Google Chrome", at: start)
        XCTAssertEqual(
            tracker.observe(held(by: 720, "Terminal"), frontmostPID: 610, frontmostName: "Google Chrome", at: at(5)),
            ["held by Terminal (pid 720) now"])
        XCTAssertEqual(tracker.hold?.since, start)
        XCTAssertTrue(tracker.observe(held(by: 720, "Terminal"), frontmostPID: 610, frontmostName: "Google Chrome", at: at(7)).isEmpty)
    }

    /// Where keys still reach PHTV there is no lock and nothing in the menu.
    func testAppThatStillTypesShowsNoLock() {
        var tracker = PHTVSecureInputTracker()
        let chrome = held(by: 610, "Google Chrome")
        _ = tracker.observe(chrome, frontmostPID: 610, frontmostName: "Google Chrome", at: start)
        XCTAssertEqual(
            tracker.observe(chrome, frontmostPID: 900, frontmostName: "Notes", keys: .reachedTap, at: at(30)),
            ["keys still reach PHTV in Notes (pid 900)"])
        XCTAssertFalse(tracker.needsAttention(at: at(30), frontmostPID: 900))
        XCTAssertNil(tracker.warning(at: at(30), frontmostPID: 900))
    }

    func testOneMissedSampleIsNotEnough() {
        var tracker = PHTVSecureInputTracker()
        let edge = held(by: 647, "Microsoft Edge")
        _ = tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", at: start)
        _ = tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(2))
        _ = tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .reachedTap, at: at(4))
        _ = tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(6))
        XCTAssertEqual(tracker.hold?.blocked, [:])
    }

    func testKeysComingBackClearTheBlock() {
        var tracker = PHTVSecureInputTracker()
        let edge = held(by: 647, "Microsoft Edge")
        _ = tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", at: start)
        _ = tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(2))
        _ = tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(4))
        XCTAssertEqual(
            tracker.observe(edge, frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .reachedTap, at: at(6)),
            ["keys reach PHTV again in Microsoft Edge (pid 647)"])
        XCTAssertFalse(tracker.needsAttention(at: at(30), frontmostPID: 647))
    }

    /// Without a holder from macOS, the blocked app and then the app that was
    /// in front when Secure Input came on are the next best guesses.
    func testUnknownHolderFallsBackToEvidence() {
        var tracker = PHTVSecureInputTracker()
        let unknown = held(by: nil, nil)
        XCTAssertEqual(
            tracker.observe(unknown, frontmostPID: 610, frontmostName: "Google Chrome", at: start),
            ["on, held by unknown, front: Google Chrome (pid 610)"])
        let early = tracker.warning(at: at(65), frontmostPID: 720)
        XCTAssertEqual(early?.title, "Có thể Google Chrome đang chặn bộ gõ")
        XCTAssertEqual(early?.switchTargetPID, 610)
        _ = tracker.observe(unknown, frontmostPID: 720, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(70))
        _ = tracker.observe(unknown, frontmostPID: 720, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(72))
        XCTAssertEqual(tracker.warning(at: at(72), frontmostPID: 720)?.title, "Microsoft Edge đang chặn bộ gõ")
    }

    func testHolderIsReadFromTheRegistryConsoleUser() {
        let users: [[String: Any]] = [
            ["kCGSSessionUserIDKey": NSNumber(value: 502), "kCGSSessionOnConsoleKey": false,
             "kCGSSessionSecureInputPID": NSNumber(value: 111)],
            ["kCGSSessionUserIDKey": NSNumber(value: 501), "kCGSSessionOnConsoleKey": true,
             "kCGSSessionSecureInputPID": NSNumber(value: 40109)],
        ]
        XCTAssertEqual(PHTVSecureInputService.ownerPID(fromConsoleUsers: users, userID: 501), 40109)
        XCTAssertEqual(PHTVSecureInputService.ownerPID(fromConsoleUsers: users, userID: 502), 111)
        XCTAssertNil(PHTVSecureInputService.ownerPID(fromConsoleUsers: nil, userID: 501))
        XCTAssertNil(PHTVSecureInputService.ownerPID(
            fromConsoleUsers: [["kCGSSessionUserIDKey": NSNumber(value: 501), "kCGSSessionOnConsoleKey": true]], userID: 501))
    }

    func testHistoryKeepsTheLatestChanges() {
        var tracker = PHTVSecureInputTracker()
        for index in 0..<12 {
            let time = at(Double(index) * 10)
            _ = tracker.observe(held(by: 610, "Google Chrome"), frontmostPID: 610, frontmostName: "Google Chrome", at: time)
            _ = tracker.observe(.disabled, frontmostPID: 610, frontmostName: "Google Chrome", at: time.addingTimeInterval(5))
        }
        XCTAssertEqual(tracker.history.count, PHTVSecureInputTracker.historyLimit)
        XCTAssertEqual(tracker.history.last?.text, "off after 5s")
    }

    func testDurations() {
        XCTAssertEqual(PHTVSecureInputTracker.logDuration(65), "1m 5s")
    }

    func testLongAppNamesAreCutInTheMenu() {
        XCTAssertEqual(PHTVSecureInputTracker.menuName("Google Chrome"), "Google Chrome")
        XCTAssertEqual(PHTVSecureInputTracker.menuName("Citrix Workspace for Universal Windows"), "Citrix Workspace fo…")
    }
}
