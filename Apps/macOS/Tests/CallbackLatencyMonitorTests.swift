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
        XCTAssertTrue(after.reportDescription.hasPrefix("\(after.slowCount) over 150 ms"))
    }

    func testEmptySnapshotReport() {
        XCTAssertEqual(PHTVCallbackLatencyMonitor.Snapshot().reportDescription, "no slow events")
    }
}
