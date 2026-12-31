//
//  EventTapPermissionLossNotificationTests.swift
//  PHTV
//
//  Verifies event-tap permission-loss notifications and bridge integration.
//

import XCTest
@testable import PHTV

@MainActor
final class EventTapPermissionLossNotificationTests: XCTestCase {
    private var hostAppDelegate: AppDelegate? {
        AppDelegate.current()
    }

    private func makeBridgeDelegateForTest() -> (delegate: AppDelegate, cleanup: () -> Void) {
        if let host = hostAppDelegate {
            return (host, {})
        }

        let fallback = AppDelegate()
        fallback.setupSwiftUIBridge()
        return (fallback, {
            fallback.cancelManagedNotificationTasks()
        })
    }

    override func setUp() async throws {
        try await super.setUp()
        PHTVEventTapService.resetPermissionLossForTesting()
        // Keep app-hosted tests deterministic by avoiding modal UI from revoke handling.
        phtvAccessibilityRevokedAlertRunner = { .alertSecondButtonReturn }
        hostAppDelegate?.stopAccessibilityMonitoring()
        hostAppDelegate?.stopHealthCheckMonitoring()
        hostAppDelegate?.automaticTCCRepairAttemptCount = Int.max
    }

    override func tearDown() async throws {
        phtvAccessibilityRevokedAlertRunner = phtvRunAccessibilityRevokedAlert
        PHTVEventTapService.resetPermissionLossForTesting()
        try await super.tearDown()
    }

    func testMarkPermissionLostPostsNotificationOnlyOncePerLossTransition() async {
        PHTVEventTapService.resetPermissionLossForTesting()

        let onceExpectation = XCTNSNotificationExpectation(
            name: NotificationName.accessibilityPermissionLost
        )
        onceExpectation.expectedFulfillmentCount = 1
        onceExpectation.assertForOverFulfill = true

        PHTVEventTapService.markPermissionLost()
        PHTVEventTapService.markPermissionLost()

        await fulfillment(of: [onceExpectation], timeout: 1.0)

        PHTVEventTapService.resetPermissionLossForTesting()
    }

    func testMarkPermissionLostPublishesReadinessFalseOnlyOncePerLossTransition() async {
        PHTVEventTapService.resetPermissionLossForTesting()

        // Posted on this thread, before the next line runs.
        nonisolated(unsafe) var readinessFalseCount = 0
        let token = NotificationCenter.default.addObserver(
            forName: NotificationName.accessibilityStatusChanged,
            object: nil,
            queue: nil
        ) { notification in
            guard let value = notification.object as? NSNumber,
                  value.boolValue == false else {
                return
            }
            readinessFalseCount += 1
        }
        defer { NotificationCenter.default.removeObserver(token) }

        PHTVEventTapService.markPermissionLost()
        PHTVEventTapService.markPermissionLost()

        await Task.yield()
        // Depending on host state, false may already be the last published readiness.
        // The invariant we enforce is "no duplicate false publish" for one loss transition.
        XCTAssertLessThanOrEqual(readinessFalseCount, 1)

        PHTVEventTapService.resetPermissionLossForTesting()
    }

    func testResetPermissionLossAllowsNotificationForNextLossTransition() async {
        PHTVEventTapService.resetPermissionLossForTesting()

        let firstLoss = XCTNSNotificationExpectation(
            name: NotificationName.accessibilityPermissionLost
        )
        PHTVEventTapService.markPermissionLost()
        await fulfillment(of: [firstLoss], timeout: 1.0)

        PHTVEventTapService.resetPermissionLossForTesting()

        let secondLoss = XCTNSNotificationExpectation(
            name: NotificationName.accessibilityPermissionLost
        )
        PHTVEventTapService.markPermissionLost()
        await fulfillment(of: [secondLoss], timeout: 1.0)

        PHTVEventTapService.resetPermissionLossForTesting()
    }

    func testMarkPermissionLostDrivesAppDelegateRevokedHandlerThroughBridge() async {
        let bridge = makeBridgeDelegateForTest()
        defer { bridge.cleanup() }
        let appDelegate = bridge.delegate
        appDelegate.automaticTCCRepairAttemptCount = Int.max
        defer {
            phtvAccessibilityRevokedAlertRunner = phtvRunAccessibilityRevokedAlert
            PHTVEventTapService.resetPermissionLossForTesting()
        }

        PHTVEventTapService.resetPermissionLossForTesting()

        var callCount = 0

        phtvAccessibilityRevokedAlertRunner = {
            callCount += 1
            return .alertSecondButtonReturn
        }

        await Task.yield()
        PHTVEventTapService.markPermissionLost()

        // Avoid XCTestExpectation in this callback path; callback can outlive test process restarts.
        for _ in 0..<50 {
            if callCount > 0 {
                break
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertGreaterThanOrEqual(callCount, 1)
    }
}
