//
//  PHTVCliProfileService.swift
//  PHTV
//
//  How fast PHTV may type into a terminal.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import os

/// The waits between the keys PHTV sends to a program in a terminal.
struct PHTVCliTimingProfile: Sendable {
    let backspaceDelayUs: UInt64
    let waitAfterBackspaceUs: UInt64
    let textDelayUs: UInt64
    var textChunkSize = 1

    /// The next key of the user waits that long after the last one of PHTV.
    var postSendBlockUs: UInt64 { max(Self.minimumBlockUs, textDelayUs * 3) }
    private static let minimumBlockUs: UInt64 = 20_000
}

enum PHTVCliProfileService {
    static let editorProfileCode: Int32 = 1
    private static let claudeCodeProfileCode: Int32 = 5

    /// 0 for a terminal nothing is known about.
    static func profileCode(forBundleId bundleId: String?, isClaudeCodeSession: Bool) -> Int32 {
        typealias App = PHTVAppDetectionService
        if isClaudeCodeSession, App.isTerminalApp(bundleId) || App.isIDEApp(bundleId) { return claudeCodeProfileCode }
        if App.isIDEApp(bundleId) { return editorProfileCode }
        if App.isFastTerminalApp(bundleId) { return 2 }
        if App.isMediumTerminalApp(bundleId) { return 3 }
        return 0
    }

    static func profile(forCode code: Int32) -> PHTVCliTimingProfile {
        switch code {
        case editorProfileCode, 2: PHTVCliTimingProfile(backspaceDelayUs: 8_000, waitAfterBackspaceUs: 25_000, textDelayUs: 8_000)
        // Apple's Terminal and others.
        case 3: PHTVCliTimingProfile(backspaceDelayUs: 12_000, waitAfterBackspaceUs: 42_000, textDelayUs: 12_000)
        case claudeCodeProfileCode: PHTVCliTimingProfile(backspaceDelayUs: 15_000, waitAfterBackspaceUs: 48_000, textDelayUs: 12_000)
        default: PHTVCliTimingProfile(backspaceDelayUs: 8_000, waitAfterBackspaceUs: 24_000, textDelayUs: 6_000)
        }
    }

    /// The faster the user types, the longer a program needs between two keys.
    /// Slows down at once and gets faster again step by step.
    static func nextSpeedFactor(gapUs: UInt64, current: Double) -> Double {
        let factor = switch gapUs {
        case 0: 1.0
        case ...20_000: 2.1
        case ...32_000: 1.6
        case ...48_000: 1.3
        default: 1.0
        }
        return factor >= current ? factor : max(1, current * 0.7 + factor * 0.3)
    }
}

/// The terminal at hand, and until when the next key of the user has to wait.
enum PHTVCliRuntimeStateService {
    private struct State {
        var profile: PHTVCliTimingProfile?
        var speedFactor = 1.0
        var lastKeyAt: UInt64 = 0
        var blockedUntil: UInt64 = 0
    }

    private static let state = OSAllocatedUnfairLock(initialState: State())

    static func applyProfile(_ profile: PHTVCliTimingProfile?) {
        state.withLock {
            $0.profile = profile
            if profile == nil { $0.blockedUntil = 0 }
        }
    }

    /// Every delay of the profile, as long as the speed of the user asks for.
    static func scaledProfile() -> (profile: PHTVCliTimingProfile, factor: Double) {
        state.withLock { ($0.profile ?? PHTVCliProfileService.profile(forCode: 0), $0.speedFactor) }
    }

    static func updateSpeedFactor(forNowMachTime now: UInt64) {
        state.withLock { state in
            let gap = state.lastKeyAt > 0 && now > state.lastKeyAt ? PHTVTimingService.machTimeToUs(now - state.lastKeyAt) : 0
            state.speedFactor = state.lastKeyAt == 0 ? 1 : PHTVCliProfileService.nextSpeedFactor(gapUs: gap, current: state.speedFactor)
            state.lastKeyAt = now
        }
    }

    static func resetSpeedState() {
        state.withLock {
            $0.speedFactor = 1
            $0.lastKeyAt = 0
        }
    }

    // MARK: - The next key

    static func scheduleBlock(forMicroseconds microseconds: UInt64, nowMachTime now: UInt64) {
        guard microseconds > 0 else { return }
        let until = now + PHTVTimingService.microsecondsToMachTime(microseconds)
        state.withLock { $0.blockedUntil = max($0.blockedUntil, until) }
    }

    static func remainingBlockMicroseconds(forNowMachTime now: UInt64) -> UInt64 {
        let until = state.withLock { $0.blockedUntil }
        return until > now ? PHTVTimingService.machTimeToUs(until - now) : 0
    }
}
