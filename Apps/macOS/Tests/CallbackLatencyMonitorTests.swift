//
//  CallbackLatencyMonitorTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class CallbackLatencyMonitorTests: XCTestCase {
    func testFastCallbacksAreNotRecorded() {
        let before = PHTVCallbackLatencyMonitor.snapshot().slowCount
        PHTVCallbackLatencyMonitor.record(startedAt: mach_absolute_time(), type: .keyDown)
        XCTAssertEqual(PHTVCallbackLatencyMonitor.snapshot().slowCount, before)
    }

    func testSlowCallbackIsRecorded() {
        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        let ticksPerMs = UInt64(1_000_000) * UInt64(timebase.denom) / UInt64(timebase.numer)
        let before = PHTVCallbackLatencyMonitor.snapshot().slowCount
        PHTVCallbackLatencyMonitor.record(startedAt: mach_absolute_time() - 400 * ticksPerMs, type: .keyDown)
        let after = PHTVCallbackLatencyMonitor.snapshot()
        XCTAssertEqual(after.slowCount, before + 1)
        XCTAssertGreaterThanOrEqual(after.lastSlowMs, 400)
        XCTAssertGreaterThanOrEqual(after.maxMs, 400)
        XCTAssertTrue(after.reportDescription.contains("; \(after.slowCount) over 150 ms"), after.reportDescription)
    }

    func testEmptySnapshotReport() {
        XCTAssertEqual(PHTVCallbackLatencyMonitor.Snapshot().reportDescription, "no slow events")
    }

    /// One slow key among many is not what a user feels as lag all the time.
    func testTheReportSaysHowLongKeysWait() {
        var snapshot = PHTVCallbackLatencyMonitor.Snapshot()
        for index in 0..<200 {
            snapshot.noteKey(heldMs: index == 7 ? 61.2 : index < 20 ? 8 : 0.3) { index == 7 ? "com.example.slow" : "com.example.app" }
        }
        XCTAssertEqual(snapshot.keyCount, 200)
        XCTAssertEqual(snapshot.holdMs(covering: 0.5), 1)
        XCTAssertEqual(snapshot.holdMs(covering: 0.99), 10)
        XCTAssertEqual(
            snapshot.reportDescription, "200 keys, half ≤ 1 ms, 99% ≤ 10 ms, longest 62 ms in com.example.slow; no slow events")
        snapshot.noteKey(heldMs: 900) { nil }
        XCTAssertNil(snapshot.holdMs(covering: 1))
        XCTAssertTrue(snapshot.reportDescription.contains("longest 900 ms;"), snapshot.reportDescription)
    }
}
