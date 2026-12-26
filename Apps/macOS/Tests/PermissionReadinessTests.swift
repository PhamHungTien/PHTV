//
//  PermissionReadinessTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import ApplicationServices
import XCTest
@testable import PHTV

final class PermissionReadinessTests: VietnameseInterfaceTestCase {

    func testResolveReturnsReadyWhenAccessibilityAndEventTapAreAvailable() {
        let state = PHTVTypingPermissionState.resolve(
            accessibilityTrusted: true,
            eventTapReady: true
        )

        XCTAssertEqual(state, .ready)
        XCTAssertTrue(state.hasAccessibilityPermission)
        XCTAssertTrue(state.isTypingPermissionReady)
    }

    func testResolveReturnsWaitingWhenAccessibilityExistsButEventTapIsNotReady() {
        let state = PHTVTypingPermissionState.resolve(
            accessibilityTrusted: true,
            eventTapReady: false
        )

        XCTAssertEqual(state, .waitingForEventTap)
        XCTAssertTrue(state.hasAccessibilityPermission)
        XCTAssertFalse(state.isTypingPermissionReady)
    }

    func testResolveReturnsAccessibilityRequiredWhenAccessibilityIsMissing() {
        let state = PHTVTypingPermissionState.resolve(
            accessibilityTrusted: false,
            eventTapReady: false
        )

        XCTAssertEqual(state, .accessibilityRequired)
        XCTAssertFalse(state.hasAccessibilityPermission)
        XCTAssertFalse(state.isTypingPermissionReady)
    }

    func testResolveRejectsImpossibleReadyStateWithoutAccessibility() {
        let state = PHTVTypingPermissionState.resolve(
            accessibilityTrusted: false,
            eventTapReady: true
        )

        XCTAssertEqual(state, .accessibilityRequired)
        XCTAssertFalse(state.hasAccessibilityPermission)
        XCTAssertFalse(state.isTypingPermissionReady)
    }

    func testGuidancePrefersAccessibilityWhenAccessibilityIsMissing() {
        let step = PHTVPermissionGuidanceStep.resolve(
            accessibilityTrusted: false,
            eventTapReady: false
        )

        XCTAssertEqual(step, .accessibility)
    }

    func testGuidanceFallsBackToRetryWhenAccessibilityExistsButTapIsNotReady() {
        let step = PHTVPermissionGuidanceStep.resolve(
            accessibilityTrusted: true,
            eventTapReady: false
        )

        XCTAssertEqual(step, .waitingForEventTap)
    }

    func testGuidanceReturnsReadyWhenAccessibilityAndTapAreAvailable() {
        let step = PHTVPermissionGuidanceStep.resolve(
            accessibilityTrusted: true,
            eventTapReady: true
        )

        XCTAssertEqual(step, .ready)
    }

    func testProbePolicyRetriesUntilReady() {
        var results: [PHTVEventTapProbeAttemptResult] = [
            .creationFailed,
            .enableFailed,
            .ready
        ]
        var delays = 0

        let outcome = PHTVPermissionService.runEventTapProbe(
            maxRetries: 3,
            retryDelay: { delays += 1 },
            attempt: { results.removeFirst() }
        )

        XCTAssertEqual(outcome, PHTVEventTapProbeOutcome(result: .ready, attempts: 3))
        XCTAssertEqual(delays, 2)
    }

    func testProbePolicyRejectsFinalDisabledTap() {
        var invalidAttempts = 0
        let outcome = PHTVPermissionService.runEventTapProbe(
            maxRetries: 3,
            retryDelay: { },
            attempt: {
                invalidAttempts += 1
                return .enableFailed
            }
        )

        XCTAssertEqual(outcome.result, .enableFailed)
        XCTAssertEqual(outcome.attempts, 3)
        XCTAssertEqual(invalidAttempts, 3)
        XCTAssertFalse(outcome.isReady)
    }

    // MARK: - Two kinds of grant since macOS 27.3

    func testMissingPermissionAsksNothingElse() {
        let answer = PHTVTypingPermission.answer(
            isTrusted: false,
            isTrustedForAllApps: { XCTFail("not needed"); return true },
            canPostEvents: { XCTFail("not needed"); return true }
        )
        XCTAssertEqual(answer, .denied)
        XCTAssertEqual(PHTVTypingPermission.resolve(answer: .denied, tapReceivesKeys: true), .missing)
    }

    func testChosenAppsAreALimitedAnswer() {
        XCTAssertEqual(
            PHTVTypingPermission.answer(isTrusted: true, isTrustedForAllApps: { false }, canPostEvents: { false }),
            .limited
        )
    }

    func testAccessToEveryAppIsFull() {
        XCTAssertEqual(
            PHTVTypingPermission.answer(isTrusted: true, isTrustedForAllApps: { true }, canPostEvents: { false }),
            .allowed
        )
        XCTAssertEqual(PHTVTypingPermission.resolve(answer: .allowed, tapReceivesKeys: nil), .full)
    }

    /// Being allowed to post keys is only possible with the full grant, so it
    /// outweighs a slow answer to the other question.
    func testPostingKeysProvesTheFullGrant() {
        XCTAssertEqual(
            PHTVTypingPermission.answer(isTrusted: true, isTrustedForAllApps: { false }, canPostEvents: { true }),
            .allowed
        )
    }

    func testBeforePerAppAccessTrustIsFull() {
        XCTAssertEqual(
            PHTVTypingPermission.answer(isTrusted: true, isTrustedForAllApps: { nil }, canPostEvents: { false }),
            .allowed
        )
    }

    /// A wrong "limited" must never switch typing off by itself.
    func testLimitedAnswerNeedsProofBeforeTypingStops() {
        let unconfirmed = PHTVTypingPermission.resolve(answer: .limited, tapReceivesKeys: nil)
        XCTAssertEqual(unconfirmed, .unconfirmed)
        XCTAssertTrue(unconfirmed.allowsTyping)

        let working = PHTVTypingPermission.resolve(answer: .limited, tapReceivesKeys: true)
        XCTAssertEqual(working, .full)

        let silent = PHTVTypingPermission.resolve(answer: .limited, tapReceivesKeys: false)
        XCTAssertEqual(silent, .chosenAppsOnly)
        XCTAssertFalse(silent.allowsTyping)
    }

    func testOneSilentTestIsNotProof() {
        var proof = PHTVKeyboardTapProof()
        XCTAssertTrue(proof.begin(at: 0))
        XCTAssertFalse(proof.begin(at: 0.1), "one test at a time")
        proof.finish(.notDelivered, at: 0.4)
        XCTAssertNil(proof.receivesKeys)

        XCTAssertFalse(proof.begin(at: 0.6), "too soon")
        XCTAssertTrue(proof.begin(at: 1.5))
        proof.finish(.notDelivered, at: 1.9)
        XCTAssertEqual(proof.receivesKeys, false)
    }

    func testOneKeyIsEnoughToGoOnTyping() {
        var proof = PHTVKeyboardTapProof()
        proof.finish(.notDelivered, at: 0)
        proof.finish(.notDelivered, at: 1)
        proof.finish(.delivered, at: 2)
        XCTAssertEqual(proof.receivesKeys, true)
        XCTAssertFalse(proof.begin(at: 30))
        XCTAssertTrue(proof.begin(at: 63))
    }

    /// Secure Input hides every key; that says nothing about the permission.
    func testSecureInputChangesNothing() {
        var proof = PHTVKeyboardTapProof()
        proof.finish(.inconclusive, at: 0)
        proof.finish(.inconclusive, at: 1)
        XCTAssertNil(proof.receivesKeys)
        proof.finish(.delivered, at: 2)
        proof.finish(.inconclusive, at: 3)
        XCTAssertEqual(proof.receivesKeys, true)
    }

    // MARK: - Accessibility queries

    func testNoAccessibilityQueriesWithoutThePermission() {
        let saved = PHTVAXQueryGate.isPermitted
        defer { PHTVAXQueryGate.isPermitted = saved }

        PHTVAXQueryGate.isPermitted = false
        XCTAssertFalse(PHTVAXQueryGate.canQuery(pid: 1))
        XCTAssertFalse(PHTVAXQueryGate.canQuery(AXUIElementCreateApplication(1)))

        PHTVAXQueryGate.isPermitted = true
        XCTAssertTrue(PHTVAXQueryGate.canQuery(pid: 1))
        XCTAssertFalse(PHTVAXQueryGate.canQuery(pid: getpid()))
    }
}
