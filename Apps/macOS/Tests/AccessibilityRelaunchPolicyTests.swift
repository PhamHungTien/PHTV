//
//  AccessibilityRelaunchPolicyTests.swift
//  PHTV
//
//  Regression tests for the Accessibility grant relaunch policy.
//

import XCTest
@testable import PHTV

final class AccessibilityRelaunchPolicyTests: XCTestCase {
    /// The tap starts in the running app after a grant, so a restart is only
    /// for the case where macOS keeps the keys back.
    func testRelaunchAfterGrantOnlyWhenTheTapStaysSilent() {
        XCTAssertTrue(phtvShouldRelaunchAfterTapSelfTest(outcome: .notDelivered, isTrusted: true, launchArguments: []))
        XCTAssertFalse(phtvShouldRelaunchAfterTapSelfTest(outcome: .delivered, isTrusted: true, launchArguments: []))
        XCTAssertFalse(phtvShouldRelaunchAfterTapSelfTest(outcome: .inconclusive, isTrusted: true, launchArguments: []))
        XCTAssertFalse(phtvShouldRelaunchAfterTapSelfTest(outcome: .notDelivered, isTrusted: false, launchArguments: []))
    }

    func testRelaunchAfterGrantHappensOnce() {
        XCTAssertFalse(
            phtvShouldRelaunchAfterTapSelfTest(
                outcome: .notDelivered,
                isTrusted: true,
                launchArguments: ["PHTV", "--phtv-relaunched-after-accessibility-grant"]
            )
        )
    }

    func testFallbackRelaunchAfterEventTapFailuresRequiresAccessibilityTrust() {
        XCTAssertTrue(
            phtvShouldFallbackRelaunchAfterEventTapFailures(
                accessibilityTrusted: true,
                needsRelaunchAfterPermission: true,
                isRelaunchAlreadyScheduled: false
            )
        )

        XCTAssertFalse(
            phtvShouldFallbackRelaunchAfterEventTapFailures(
                accessibilityTrusted: false,
                needsRelaunchAfterPermission: true,
                isRelaunchAlreadyScheduled: false
            )
        )

        XCTAssertFalse(
            phtvShouldFallbackRelaunchAfterEventTapFailures(
                accessibilityTrusted: true,
                needsRelaunchAfterPermission: true,
                isRelaunchAlreadyScheduled: true
            )
        )
    }

    func testFallbackRelaunchAfterEventTapFailuresDoesNotFireWhenAppLaunchedWithAccessibilityAlreadyTrusted() {
        XCTAssertFalse(
            phtvShouldFallbackRelaunchAfterEventTapFailures(
                accessibilityTrusted: true,
                needsRelaunchAfterPermission: false,
                isRelaunchAlreadyScheduled: false
            )
        )
    }

    func testInProcessRecoveryStopsWhenRelaunchIsAlreadyScheduled() {
        XCTAssertTrue(
            phtvShouldPerformInProcessRecovery(isRelaunchAlreadyScheduled: false)
        )
        XCTAssertFalse(
            phtvShouldPerformInProcessRecovery(isRelaunchAlreadyScheduled: true)
        )
    }

    func testDeferredRelaunchProcessArgumentsCarryParentPIDBundlePathAndLaunchArgs() {
        let arguments = phtvDeferredRelaunchProcessArguments(
            parentPID: 1234,
            bundlePath: "/Applications/PHTV.app",
            launchArguments: ["--phtv-relaunched-after-accessibility-grant"]
        )

        XCTAssertEqual(arguments[0], "-c")
        XCTAssertTrue(arguments[1].contains("kill -0"))
        XCTAssertTrue(arguments[1].contains("/usr/bin/open -n"))
        XCTAssertEqual(arguments[2], "sh")
        XCTAssertEqual(arguments[3], "1234")
        XCTAssertEqual(arguments[4], "/Applications/PHTV.app")
        XCTAssertEqual(arguments[5], "--phtv-relaunched-after-accessibility-grant")
    }
}
