//
//  PHTVStandInPolicy.swift
//  PHTV
//
//  Decides when the input method of macOS types in PHTV's place.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// What PHTV knows while macOS keeps the keys from it.
struct PHTVStandInSituation: Equatable, Sendable {
    enum App: Equatable, Sendable {
        /// Built on Chromium: Chrome, Edge, Cốc Cốc, Zalo, any Electron app.
        case chromium
        case ordinary
        /// Takes the keys as they are typed: a terminal, a virtual machine, a
        /// password manager, PHTV itself.
        case rawKeys
        /// macOS asks for something, mostly a password.
        case prompt
    }

    enum Field: Equatable, Sendable {
        /// Takes several lines, so it is never for a password.
        case textArea
        case textField
        case password
        case unknown
    }

    enum Source: Equatable, Sendable {
        /// A plain keyboard, the one PHTV types on.
        case layout
        case standIn
        case other
    }

    /// Secure Event Input is on: no event tap gets any key.
    var keysAreWithheld = false
    var withheldFor: TimeInterval = 0
    /// Vietnamese is on in PHTV, and macOS can type it the same way.
    var typesVietnamese = false
    var source = Source.layout
    /// Another app came to the front a moment ago. macOS can keep an input
    /// source for each app, and then it changes the source by itself.
    var appJustChanged = false
    var app = App.ordinary
    var field = Field.unknown
    /// The app in front is the one that had Secure Input turned on.
    var holderIsInFront = false
    /// Its window shows another page than when Secure Input came on.
    var holderHasMovedOn = false
    /// Keys typed in the app in front that never reached PHTV.
    var missedKeys = 0
    var secondsSinceKey: TimeInterval = .infinity
    /// Whoever has the keyboard must not lose it, not even for a moment.
    var isDelicate = false
}

/// macOS keeps every key from programs like PHTV while any app has Secure
/// Event Input on. A password field turns it on for a moment, but some apps
/// leave it on: a browser after signing in, the login window after unlocking.
/// PHTV cannot type anywhere until they let go. Input methods still get the
/// keys, so PHTV has the one built into macOS type meanwhile.
///
/// One thing must never happen: marks in a password the user cannot see. The
/// input method adds them in ordinary password fields too, and while another
/// app holds Secure Input nothing in macOS gives such a field away. So the
/// stand-in starts by itself only where that is ruled out:
/// - in a field that Accessibility describes as ordinary text, or
/// - in an app built on Chromium, which keeps input methods out of password
///   fields, also while the password is shown (`-[RenderWidgetHostViewCocoa
///   inputContext]`).
/// Anywhere else the user can ask for it from the menu.
enum PHTVStandInPolicy {
    enum Phase: Equatable, Sendable {
        case off
        case typing
        /// On loan, but the keyboard is back on the plain layout for now.
        case resting
        /// The user changed the keyboard. Only tidying up is left to do.
        case declined
    }

    enum Step: Equatable, Sendable {
        case stay
        case begin
        case rest
        case resume
        /// The user changed the keyboard to something else.
        case decline
        /// The user changed it to the stand-in, so it may type anywhere.
        case adopt
        case end
    }

    /// Two keys tell typing from a single shortcut, and most first words still
    /// come out right: the marks go on the vowels, after the first letters.
    static let missedKeysToBegin = 2
    static let shortestHold: TimeInterval = 0.5
    static let shortestHoldAfterMovingOn: TimeInterval = 3
    /// The app that turned Secure Input on is in front, so it may well be a
    /// password that is being typed. Hardly any is longer than this.
    static let missedKeysInHolder = 30
    static let shortestHoldInFront: TimeInterval = 10
    /// By then the password is in and the app just did not let go.
    static let longestSignIn: TimeInterval = 60
    /// The keyboard changes hands only while the user types: at any other time
    /// nobody needs it.
    static let stillTyping: TimeInterval = 2
    /// PHTV takes over again between two words, never inside one.
    static let pauseBeforeEnd: TimeInterval = 1.2

    static func step(in phase: Phase, _ now: PHTVStandInSituation, wasAskedFor: Bool) -> Step {
        switch phase {
        case .off:
            guard now.keysAreWithheld, now.typesVietnamese, now.source == .layout,
                  mayType(now, wasAskedFor: false), hasEvidence(now), !now.isDelicate else { return .stay }
            return .begin

        case .typing:
            guard now.source == .standIn else {
                return now.source == .layout && now.appJustChanged ? .rest : .decline
            }
            guard now.typesVietnamese else { return .end }
            guard now.keysAreWithheld else {
                return now.secondsSinceKey >= pauseBeforeEnd ? .end : .stay
            }
            return mayType(now, wasAskedFor: wasAskedFor) ? .stay : .rest

        case .resting:
            guard now.source != .standIn else { return .adopt }
            guard now.source == .layout else { return .decline }
            guard now.keysAreWithheld, now.typesVietnamese else { return .end }
            guard now.missedKeys > 0, now.secondsSinceKey < stillTyping, !now.isDelicate,
                  mayType(now, wasAskedFor: wasAskedFor) else { return .stay }
            return .resume

        case .declined:
            guard now.keysAreWithheld else { return .end }
            return now.source == .standIn ? .adopt : .stay
        }
    }

    static func mayType(_ now: PHTVStandInSituation, wasAskedFor: Bool) -> Bool {
        guard now.field != .password, now.app != .prompt else { return false }
        if wasAskedFor { return true }
        switch now.app {
        case .rawKeys, .prompt: return false
        case .chromium: return true
        case .ordinary: return now.field == .textArea || now.field == .textField
        }
    }

    private static func hasEvidence(_ now: PHTVStandInSituation) -> Bool {
        guard now.missedKeys >= missedKeysToBegin, now.secondsSinceKey < stillTyping else { return false }
        let mayBePassword = now.holderIsInFront && now.field != .textArea
        guard mayBePassword, now.withheldFor < longestSignIn else { return now.withheldFor >= shortestHold }
        // After signing in the page with the password field is gone.
        if now.holderHasMovedOn { return now.withheldFor >= shortestHoldAfterMovingOn }
        guard now.withheldFor >= shortestHoldInFront else { return false }
        return now.field == .textField || now.missedKeys >= missedKeysInHolder
    }
}
