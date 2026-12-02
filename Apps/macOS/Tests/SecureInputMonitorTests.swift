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
    private let chrome = PHTVSecureInputService.Status(isEnabled: true, ownerPID: 610, ownerName: "Google Chrome")
    private let edge = PHTVSecureInputService.Status(isEnabled: true, ownerPID: 720, ownerName: "Microsoft Edge")
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testBackgroundHolderNeedsAttentionAfterTwentySeconds() {
        var tracker = PHTVSecureInputTracker()
        let changes = tracker.observe(chrome, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start)
        XCTAssertEqual(changes, ["on, holder Google Chrome (pid 610), in the background, front: Microsoft Edge"])
        XCTAssertFalse(tracker.needsAttention(at: start.addingTimeInterval(19)))
        XCTAssertTrue(tracker.needsAttention(at: start.addingTimeInterval(20)))

        let warning = tracker.warning(at: start.addingTimeInterval(125))
        XCTAssertEqual(warning?.title, "Google Chrome (chạy nền) đang giữ Nhập liệu bảo mật · 2 phút")
        XCTAssertEqual(warning?.switchTargetPID, 610)
        XCTAssertEqual(tracker.reportDescription(at: start.addingTimeInterval(125)),
                       "⚠️ On for 2m 5s — Google Chrome (pid 610), in the background")
    }

    func testShortHoldInFrontStaysQuiet() {
        var tracker = PHTVSecureInputTracker()
        _ = tracker.observe(edge, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start)
        XCTAssertFalse(tracker.needsAttention(at: start.addingTimeInterval(8)))
        let warning = tracker.warning(at: start.addingTimeInterval(8))
        XCTAssertEqual(warning?.title, "Microsoft Edge đang bật Nhập liệu bảo mật")
        XCTAssertNil(warning?.switchTargetPID)

        let changes = tracker.observe(.disabled, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start.addingTimeInterval(9))
        XCTAssertEqual(changes, ["off after 9s, last holder Microsoft Edge (pid 720)"])
        XCTAssertNil(tracker.hold)
        XCTAssertNil(tracker.warning(at: start.addingTimeInterval(9)))
        XCTAssertEqual(tracker.reportDescription(at: start.addingTimeInterval(9)), "Off")
    }

    func testHolderMovingToTheFrontKeepsTheHold() {
        var tracker = PHTVSecureInputTracker()
        _ = tracker.observe(chrome, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start)
        XCTAssertEqual(
            tracker.observe(chrome, frontmostPID: 610, frontmostName: "Google Chrome", at: start.addingTimeInterval(30)),
            ["Google Chrome (pid 610) came to the front, still holding"])
        XCTAssertEqual(
            tracker.observe(chrome, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start.addingTimeInterval(40)),
            ["Google Chrome (pid 610) went to the background, still holding"])
        XCTAssertEqual(tracker.hold?.since, start)
        XCTAssertTrue(tracker.observe(chrome, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start.addingTimeInterval(42)).isEmpty)
    }

    func testNewHolderKeepsTheStartOfTheBlock() {
        var tracker = PHTVSecureInputTracker()
        _ = tracker.observe(chrome, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start)
        let changes = tracker.observe(edge, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start.addingTimeInterval(50))
        XCTAssertEqual(changes, ["holder now Microsoft Edge (pid 720), in front"])
        XCTAssertEqual(tracker.hold?.since, start)
        XCTAssertTrue(tracker.needsAttention(at: start.addingTimeInterval(50)))
    }

    func testUnknownHolderPointsAtTheScreenLock() {
        var tracker = PHTVSecureInputTracker()
        let unknown = PHTVSecureInputService.Status(isEnabled: true, ownerPID: nil, ownerName: nil)
        XCTAssertEqual(
            tracker.observe(unknown, frontmostPID: 720, frontmostName: "Microsoft Edge", at: start),
            ["on, holder unknown, front: Microsoft Edge"])
        XCTAssertEqual(tracker.warning(at: start.addingTimeInterval(3700))?.title,
                       "macOS đang bật Nhập liệu bảo mật · 1 giờ 1 phút")
        XCTAssertEqual(tracker.reportDescription(at: start.addingTimeInterval(61)), "⚠️ On for 1m 1s — unknown")
    }

    func testHistoryKeepsTheLatestChanges() {
        var tracker = PHTVSecureInputTracker()
        for index in 0..<10 {
            let time = start.addingTimeInterval(Double(index) * 10)
            _ = tracker.observe(chrome, frontmostPID: 720, frontmostName: "Microsoft Edge", at: time)
            _ = tracker.observe(.disabled, frontmostPID: 720, frontmostName: "Microsoft Edge", at: time.addingTimeInterval(5))
        }
        XCTAssertEqual(tracker.history.count, PHTVSecureInputTracker.historyLimit)
        XCTAssertEqual(tracker.history.last?.text, "off after 5s, last holder Google Chrome (pid 610)")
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
