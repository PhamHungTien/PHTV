//
//  SecureInputMonitorTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class SecureInputMonitorTests: XCTestCase {
    // On macOS 27 the session names whichever app is in front.
    private func status(_ pid: pid_t, _ name: String) -> PHTVSecureInputService.Status {
        PHTVSecureInputService.Status(isEnabled: true, ownerPID: pid, ownerName: name)
    }
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    /// Issue #246: Secure Input stays on, keys typed in Edge never reach the
    /// tap while Terminal keeps working. The warning names Edge, not
    /// whichever app macOS reports.
    func testBlockedAppIsTheOneWhoseKeysGoMissing() {
        var tracker = PHTVSecureInputTracker()
        XCTAssertEqual(
            tracker.observe(status(40109, "Google Chrome"), frontmostPID: 40109, frontmostName: "Google Chrome", at: start),
            ["on while Google Chrome (pid 40109) was in front (macOS names Google Chrome (pid 40109))"])
        XCTAssertEqual(
            tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(2)),
            [])
        XCTAssertEqual(
            tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(4)),
            ["keys typed in Microsoft Edge (pid 647) do not reach PHTV"])
        XCTAssertEqual(
            tracker.observe(status(10874, "Terminal"), frontmostPID: 10874, frontmostName: "Terminal", keys: .reachedTap, at: at(6)),
            ["keys still reach PHTV in Terminal (pid 10874)"])

        // Terminal types fine: no lock while it is in front.
        XCTAssertFalse(tracker.needsAttention(at: at(30), frontmostPID: 10874))
        XCTAssertEqual(tracker.warning(at: at(30), frontmostPID: 10874)?.title,
                       "Microsoft Edge đang chặn bộ gõ · 30 giây")
        // Back in Edge: lock, and the advice is to quit Edge.
        XCTAssertTrue(tracker.needsAttention(at: at(30), frontmostPID: 647))
        let warning = tracker.warning(at: at(125), frontmostPID: 647)
        XCTAssertEqual(warning?.title, "Microsoft Edge đang chặn bộ gõ · 2 phút")
        XCTAssertTrue(warning?.hint.contains("Thoát hẳn Microsoft Edge") == true)
        XCTAssertNil(warning?.switchTargetPID)
        XCTAssertEqual(
            tracker.reportDescription(at: at(125)),
            "⚠️ On for 2m 5s, started with Google Chrome (pid 40109) in front, macOS names Terminal (pid 10874); keys blocked in Microsoft Edge (pid 647); keys reach PHTV in Terminal (pid 10874)")

        XCTAssertEqual(
            tracker.observe(.disabled, frontmostPID: 647, frontmostName: "Microsoft Edge", at: at(130)),
            ["off after 2m 10s; keys were blocked in Microsoft Edge (pid 647)"])
        XCTAssertNil(tracker.hold)
    }

    func testOneMissedSampleIsNotEnough() {
        var tracker = PHTVSecureInputTracker()
        _ = tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", at: start)
        _ = tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(2))
        _ = tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .reachedTap, at: at(4))
        _ = tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(6))
        XCTAssertEqual(tracker.hold?.blocked, [:])
        XCTAssertFalse(tracker.needsAttention(at: at(30), frontmostPID: 647))
    }

    func testKeysComingBackClearTheBlock() {
        var tracker = PHTVSecureInputTracker()
        _ = tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", at: start)
        _ = tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(2))
        _ = tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .missedTap, at: at(4))
        XCTAssertEqual(
            tracker.observe(status(647, "Microsoft Edge"), frontmostPID: 647, frontmostName: "Microsoft Edge", keys: .reachedTap, at: at(6)),
            ["keys reach PHTV again in Microsoft Edge (pid 647)"])
        XCTAssertFalse(tracker.needsAttention(at: at(30), frontmostPID: 647))
    }

    /// Nothing typed yet: the app that was in front when Secure Input came on
    /// is the likeliest holder, so the menu offers to bring it forward.
    func testWithoutTypingTheStartingAppIsSuggested() {
        var tracker = PHTVSecureInputTracker()
        _ = tracker.observe(status(610, "Google Chrome"), frontmostPID: 610, frontmostName: "Google Chrome", at: start)
        _ = tracker.observe(status(720, "Microsoft Edge"), frontmostPID: 720, frontmostName: "Microsoft Edge", at: at(10))
        XCTAssertFalse(tracker.needsAttention(at: at(19), frontmostPID: 720))
        XCTAssertTrue(tracker.needsAttention(at: at(20), frontmostPID: 720))
        let warning = tracker.warning(at: at(65), frontmostPID: 720)
        XCTAssertEqual(warning?.title, "Có thể Google Chrome đang giữ Nhập liệu bảo mật · 1 phút")
        XCTAssertEqual(warning?.switchTargetPID, 610)
        XCTAssertEqual(tracker.warning(at: at(8), frontmostPID: 610)?.title, "Google Chrome đang bật Nhập liệu bảo mật")
    }

    func testUnknownStartingApp() {
        var tracker = PHTVSecureInputTracker()
        let unknown = PHTVSecureInputService.Status(isEnabled: true, ownerPID: nil, ownerName: nil)
        XCTAssertEqual(
            tracker.observe(unknown, frontmostPID: nil, frontmostName: nil, at: start),
            ["on while unknown was in front (macOS names unknown)"])
        XCTAssertEqual(tracker.warning(at: at(3700), frontmostPID: nil)?.title,
                       "Nhập liệu bảo mật đang bật · 1 giờ 1 phút")
    }

    func testHistoryKeepsTheLatestChanges() {
        var tracker = PHTVSecureInputTracker()
        for index in 0..<12 {
            let time = at(Double(index) * 10)
            _ = tracker.observe(status(610, "Google Chrome"), frontmostPID: 610, frontmostName: "Google Chrome", at: time)
            _ = tracker.observe(.disabled, frontmostPID: 610, frontmostName: "Google Chrome", at: time.addingTimeInterval(5))
        }
        XCTAssertEqual(tracker.history.count, PHTVSecureInputTracker.historyLimit)
        XCTAssertEqual(tracker.history.last?.text, "off after 5s")
    }

    func testDurations() {
        XCTAssertEqual(PHTVSecureInputTracker.logDuration(5), "5s")
        XCTAssertEqual(PHTVSecureInputTracker.logDuration(65), "1m 5s")
        XCTAssertEqual(PHTVSecureInputTracker.logDuration(3725), "1h 2m")
        XCTAssertEqual(PHTVSecureInputTracker.menuDuration(25), "25 giây")
        XCTAssertEqual(PHTVSecureInputTracker.menuDuration(600), "10 phút")
        XCTAssertEqual(PHTVSecureInputTracker.menuDuration(7200), "2 giờ")
    }
}
