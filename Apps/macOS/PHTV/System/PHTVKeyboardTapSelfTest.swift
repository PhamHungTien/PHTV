//
//  PHTVKeyboardTapSelfTest.swift
//  PHTV
//
//  Asks macOS for proof that a keyboard tap of this process receives keys.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import CoreGraphics
import Foundation

/// A tap can exist and count as enabled while macOS never sends it a key:
/// with "Choose Apps" on macOS 27.3, or when a permission granted a moment
/// ago has not reached the window server. The test posts one marked key-up
/// that no app reacts to, catches it in a tap of its own and swallows it.
enum PHTVKeyboardTapSelfTest {
    enum Outcome: Equatable, Sendable {
        case delivered
        case notDelivered
        /// Secure Input hides every key from every tap; nothing can be told.
        case inconclusive
    }

    static func run(timeout: TimeInterval = 0.4) async -> Outcome {
        guard !PHTVSecureInputService.currentStatus().isEnabled else { return .inconclusive }
        return await withCheckedContinuation { continuation in
            let thread = Thread {
                continuation.resume(returning: probe(timeout: timeout) ? .delivered : .notDelivered)
            }
            thread.name = "com.phamhungtien.phtv.tap-self-test"
            thread.start()
        }
    }

    private final class Receipt {
        var isDelivered = false
    }

    private static func probe(timeout: TimeInterval) -> Bool {
        let receipt = Receipt()
        guard let tap = CGEvent.tapCreate(
            tap: PHTVKeyboardEventTapConfiguration.location,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(1) << CGEventMask(CGEventType.keyUp.rawValue),
            callback: { _, _, event, refcon in
                guard let refcon,
                      event.getIntegerValueField(.eventSourceUserData) == EventSourceMarker.selfTest else {
                    return Unmanaged.passUnretained(event)
                }
                Unmanaged<Receipt>.fromOpaque(refcon).takeUnretainedValue().isDelivered = true
                CFRunLoopStop(CFRunLoopGetCurrent())
                return nil
            },
            userInfo: Unmanaged.passUnretained(receipt).toOpaque()
        ), let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            return false
        }
        let runLoop = CFRunLoopGetCurrent()
        CFRunLoopAddSource(runLoop, source, .defaultMode)
        CGEvent.tapEnable(tap: tap, enable: true)
        defer {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFRunLoopRemoveSource(runLoop, source, .defaultMode)
            CFMachPortInvalidate(tap)
        }

        // Key code 0x7F belongs to no key, and a key-up alone types nothing.
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 0x7F, keyDown: false) else {
            return false
        }
        event.flags = []
        event.setIntegerValueField(.eventSourceUserData, value: EventSourceMarker.selfTest)
        event.post(tap: .cgSessionEventTap)

        let deadline = CFAbsoluteTimeGetCurrent() + timeout
        while !receipt.isDelivered {
            let remaining = deadline - CFAbsoluteTimeGetCurrent()
            guard remaining > 0 else { break }
            CFRunLoopRunInMode(.defaultMode, remaining, false)
        }
        return receipt.isDelivered
    }
}

/// What the self-tests of this process add up to.
struct PHTVKeyboardTapProof: Equatable, Sendable {
    /// One silent test can be bad luck right after the permission came.
    static let silentTestsNeeded = 2

    private(set) var receivesKeys: Bool?
    private var silentTests = 0
    private var testedAt: TimeInterval?
    private var isTesting = false

    /// Asks to run a test. Refused while one runs or when the last one still
    /// counts.
    mutating func begin(at now: TimeInterval) -> Bool {
        guard !isTesting else { return false }
        if let testedAt, now - testedAt < interval { return false }
        isTesting = true
        return true
    }

    mutating func finish(_ outcome: PHTVKeyboardTapSelfTest.Outcome, at now: TimeInterval) {
        isTesting = false
        testedAt = now
        switch outcome {
        case .delivered:
            receivesKeys = true
            silentTests = 0
        case .notDelivered:
            silentTests += 1
            if silentTests >= Self.silentTestsNeeded { receivesKeys = false }
        case .inconclusive:
            break
        }
    }

    /// Quick while someone may be fixing it, seldom once keys arrive.
    private var interval: TimeInterval {
        switch receivesKeys {
        case nil: return 0.8
        case false?: return 2
        case true?: return 60
        }
    }
}
