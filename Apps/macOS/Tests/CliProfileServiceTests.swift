//
//  CliProfileServiceTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
import Darwin
@testable import PHTV

final class CliProfileServiceTests: XCTestCase {

    func testContainsClaudeCodeKeywordMatchesStandaloneCommand() {
        XCTAssertTrue(PHTVAppDetectionService.containsClaudeCodeKeyword("claude"))
        XCTAssertTrue(PHTVAppDetectionService.containsClaudeCodeKeyword("claude-code"))
        XCTAssertTrue(PHTVAppDetectionService.containsClaudeCodeKeyword("Claude Code - Session"))
        XCTAssertTrue(PHTVAppDetectionService.containsClaudeCodeKeyword("Running claude-2 in terminal"))
    }

    func testContainsClaudeCodeKeywordRejectsUnrelatedWindowTitles() {
        XCTAssertFalse(PHTVAppDetectionService.containsClaudeCodeKeyword("Terminal — zsh"))
        XCTAssertFalse(PHTVAppDetectionService.containsClaudeCodeKeyword("claudette project notes"))
        XCTAssertFalse(PHTVAppDetectionService.containsClaudeCodeKeyword(nil))
    }

    func testClaudeCodeSessionUsesDedicatedCliProfileForTerminalApps() {
        XCTAssertEqual(
            PHTVCliProfileService.profileCode(
                forBundleId: "com.googlecode.iterm2",
                isClaudeCodeSession: true
            ),
            5
        )
    }

    func testClaudeCodeSessionUsesDedicatedCliProfileForIDEApps() {
        XCTAssertEqual(
            PHTVCliProfileService.profileCode(
                forBundleId: "com.microsoft.vscode",
                isClaudeCodeSession: true
            ),
            5
        )
    }

    func testNonCliAppsDoNotReceiveClaudeCodeProfile() {
        XCTAssertEqual(
            PHTVCliProfileService.profileCode(
                forBundleId: "com.apple.Safari",
                isClaudeCodeSession: true
            ),
            0
        )
    }

    func testTheNextKeyWaitsForTheLongestBlock() {
        defer { PHTVCliRuntimeStateService.applyProfile(nil) }
        PHTVCliRuntimeStateService.applyProfile(PHTVCliProfileService.profile(forCode: 3))
        let now = mach_absolute_time()
        XCTAssertEqual(PHTVCliRuntimeStateService.remainingBlockMicroseconds(forNowMachTime: now), 0)
        PHTVCliRuntimeStateService.scheduleBlock(forMicroseconds: 42_000, nowMachTime: now)
        PHTVCliRuntimeStateService.scheduleBlock(forMicroseconds: 20_000, nowMachTime: now)
        XCTAssertTrue((41_000...43_000).contains(PHTVCliRuntimeStateService.remainingBlockMicroseconds(forNowMachTime: now)))
        PHTVCliRuntimeStateService.applyProfile(nil)
        XCTAssertEqual(PHTVCliRuntimeStateService.remainingBlockMicroseconds(forNowMachTime: now), 0)
    }

    func testFasterTypingMakesPHTVSlowerAtOnceAndFasterAgainStepByStep() {
        XCTAssertEqual(PHTVCliProfileService.nextSpeedFactor(gapUs: 15_000, current: 1), 2.1)
        XCTAssertEqual(PHTVCliProfileService.nextSpeedFactor(gapUs: 40_000, current: 1), 1.3)
        let slower = PHTVCliProfileService.nextSpeedFactor(gapUs: 200_000, current: 2.1)
        XCTAssertTrue((1.7...1.8).contains(slower))
        XCTAssertEqual(PHTVCliProfileService.nextSpeedFactor(gapUs: 200_000, current: 1), 1)
    }

    func testFastTerminalProfileUsesStableDelays() {
        let profile = PHTVCliProfileService.profile(forCode: 2)

        XCTAssertEqual(profile.backspaceDelayUs, 8_000)
        XCTAssertEqual(profile.waitAfterBackspaceUs, 25_000)
        XCTAssertEqual(profile.textDelayUs, 8_000)
        XCTAssertEqual(profile.textChunkSize, 1)
    }
}
