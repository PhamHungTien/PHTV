//
//  PHTVStandInTypist.swift
//  PHTV
//
//  Has the input method of macOS type while PHTV gets no keys.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// Follows the rules of `PHTVStandInPolicy`: selects the Vietnamese input
/// method of macOS when macOS keeps the keys from PHTV, and puts everything
/// back when they return. What it changed in macOS is written down first, so
/// the next launch can tidy up after a crash.
@MainActor
final class PHTVStandInTypist {
    static let shared = PHTVStandInTypist()

    /// What was changed in macOS and has to be put back.
    struct Loan: Codable, Equatable {
        /// The mode that types meanwhile.
        var mode: String
        /// The keyboard to go back to.
        var layout: String
        /// Input sources that were off before.
        var turnedOn: [String]
    }

    struct Place: Equatable {
        var pid: pid_t = 0
        var app = PHTVStandInSituation.App.ordinary
        var field = PHTVStandInSituation.Field.unknown
        var isDelicate = false
    }

    struct KeyClock: Equatable {
        /// Keys pressed on the Mac's keyboards so far, whoever got them.
        var typed: UInt32 = 0
        /// Clicks so far: another way to get to another field.
        var clicked: UInt32 = 0
        var secondsSinceLast: TimeInterval = .infinity
        /// When the event tap last got one.
        var lastSeen: UInt64 = 0
    }

    /// Everything outside this class, so tests can stand in for the Mac.
    struct World {
        var uptime: @MainActor () -> TimeInterval
        var keysAreWithheld: @MainActor () -> Bool
        var holderPID: @MainActor () -> pid_t?
        /// PHTV's typing method, while it is set to Vietnamese and macOS has
        /// an equivalent.
        var inputType: @MainActor () -> Int?
        var frontPID: @MainActor () -> pid_t
        /// Only compared with an earlier one, never kept or logged as text.
        var windowTitle: @MainActor () -> String?
        var place: @MainActor () -> Place
        var keys: @MainActor () -> KeyClock
        var takeKeyboard: @MainActor (
            _ change: @MainActor () -> Bool, _ undo: @MainActor () -> Void) async -> PHTVKeyboardPulse.Outcome
        /// The input source is another one now, so the event tap has to know.
        var keyboardChanged: @MainActor () -> Void = {}
        var defaults: UserDefaults
        /// The input method may still be handing over its last word.
        var tidiesAfter: Duration = .seconds(1)
        var checksByItself = true
    }

    private let control: PHTVInputSourceControl
    private let world: World

    private(set) var phase = PHTVStandInPolicy.Phase.off
    private(set) var loan: Loan?
    private(set) var timesUsed = 0
    private var wasAskedFor = false
    /// macOS refused, or the user is going through the fields of a form. Both
    /// are left alone for a while.
    private var waitsUntil: TimeInterval = 0
    private static let waitAfterRefusal: TimeInterval = 60
    private static let waitAfterTab: TimeInterval = 1
    private var isChanging = false
    private var change: Task<Void, Never>?
    /// PHTV's menu is open. It would close if the keyboard changed hands.
    var isMenuOpen = false
    private var withheldSince: TimeInterval?
    /// The window in front when macOS began to withhold the keys.
    private var firstWindow: (pid: pid_t, title: Int)?
    private var holderHasMovedOn = false
    private var lastPlace = Place()
    private var lastLook: (at: TimeInterval, keys: KeyClock, front: pid_t)?
    private var loggedPlace: Place?
    private var watch: Task<Void, Never>?
    private var tidying: Task<Void, Never>?

    private var missedKeys = 0
    private var countedKeys: UInt32 = 0
    private var lastSeen: UInt64 = 0
    private var frontPID: pid_t = 0
    private var frontSince: TimeInterval = 0

    init(control: PHTVInputSourceControl = .system, world: World = .system) {
        self.control = control
        self.world = world
    }

    /// The other input method is selected because PHTV asked for it.
    var isTyping: Bool { phase == .typing || (isChanging && loan != nil) }

    // MARK: - Watching

    /// Called by the regular health check and when the app in front changes.
    /// While the keys are withheld it keeps checking by itself.
    func check() {
        guard !isChanging, !isMenuOpen else { return }
        let now = world.uptime()
        guard world.keysAreWithheld() else {
            withheldSince = nil
            firstWindow = nil
            holderHasMovedOn = false
            loggedPlace = nil
            missedKeys = 0
            waitsUntil = 0
            if loan != nil { act(on: look(now: now)) }
            return
        }
        if withheldSince == nil {
            withheldSince = now
            firstWindow = world.windowTitle().map { (world.frontPID(), $0.hashValue) }
            startCountingKeys()
        }
        countKeys()
        let typesVietnamese = world.inputType() != nil
        let hasNews = phase != .typing || !typesVietnamese || !nothingHappened(since: now)
        if loan != nil ? hasNews : (typesVietnamese && isTypingInVain && now >= waitsUntil && isAllowed) {
            act(on: look(now: now))
        }
        if loan != nil || typesVietnamese { keepWatching() }
    }

    /// Without a key or a click the user is most likely still in the same
    /// field, so it is asked about less often.
    private func nothingHappened(since now: TimeInterval) -> Bool {
        guard let lastLook, now - lastLook.at < 0.4 else { return false }
        let keys = world.keys()
        return keys.typed == lastLook.keys.typed && keys.clicked == lastLook.keys.clicked && world.frontPID() == lastLook.front
    }

    private func look(now: TimeInterval) -> PHTVStandInSituation {
        lastLook = (now, world.keys(), world.frontPID())
        // Where the user types matters only while someone does.
        let place = phase == .typing || isTypingInVain ? world.place() : lastPlace
        if place.field == .password { missedKeys = 0 }
        lastPlace = place
        if let firstWindow, !holderHasMovedOn, place.pid == firstWindow.pid, let title = world.windowTitle() {
            holderHasMovedOn = title.hashValue != firstWindow.title
        }
        let current = control.current()
        let source: PHTVStandInSituation.Source =
            if let loan, current?.identifier == loan.mode { .standIn }
            else if current?.isInputMethod == false { .layout }
            else { .other }
        return PHTVStandInSituation(
            keysAreWithheld: withheldSince != nil,
            withheldFor: withheldSince.map { now - $0 } ?? 0,
            typesVietnamese: world.inputType() != nil,
            source: source,
            appJustChanged: now - frontSince < 1,
            app: place.app,
            field: place.field,
            holderIsInFront: phase == .off && world.holderPID() == place.pid,
            holderHasMovedOn: holderHasMovedOn,
            missedKeys: missedKeys,
            secondsSinceKey: world.keys().secondsSinceLast,
            isDelicate: place.isDelicate || now < waitsUntil)
    }

    private func act(on situation: PHTVStandInSituation) {
        switch PHTVStandInPolicy.step(in: phase, situation, wasAskedFor: wasAskedFor) {
        case .stay:
            // Why nothing happens although the user is typing.
            if phase == .off, situation.missedKeys >= PHTVStandInPolicy.missedKeysToBegin, loggedPlace != lastPlace {
                loggedPlace = lastPlace
                log("keys withheld, waiting: \(situation.app) app, \(situation.field) field, held by it: \(situation.holderIsInFront), delicate: \(situation.isDelicate)")
            }
        case .begin:
            begin()
        case .rest:
            rest()
        case .resume:
            giveKeyboard(reason: "goes on")
        case .decline:
            log("the user changed the keyboard, no longer typing for PHTV")
            phase = .declined
        case .adopt:
            wasAskedFor = true
            phase = .typing
            world.keyboardChanged()
        case .end:
            end(reason: situation.keysAreWithheld ? "PHTV is set to English" : "PHTV gets the keys again")
        }
    }

    private func keepWatching() {
        guard world.checksByItself, watch == nil else { return }
        watch = Task { [weak self] in
            while let self, !Task.isCancelled, self.hasReasonToWatch {
                try? await Task.sleep(for: self.pace)
                self.check()
            }
            self?.watch = nil
        }
    }

    private var hasReasonToWatch: Bool {
        loan != nil || (withheldSince != nil && world.inputType() != nil)
    }

    private var pace: Duration {
        // A password field has to be noticed before the first key is typed, and
        // the marks should be missing from as few words as possible.
        phase == .typing || world.keys().secondsSinceLast < 1 ? .milliseconds(100) : .milliseconds(250)
    }

    // MARK: - Keys PHTV did not get

    private var isTypingInVain: Bool {
        missedKeys > 0 && world.keys().secondsSinceLast < PHTVStandInPolicy.stillTyping
    }

    private func startCountingKeys() {
        let keys = world.keys()
        missedKeys = 0
        countedKeys = keys.typed
        lastSeen = keys.lastSeen
        let front = world.frontPID()
        if front != frontPID { frontSince = world.uptime() }
        frontPID = front
    }

    /// A key that was pressed but never reached the event tap was withheld. It
    /// takes a moment to get there, so the newest one is not counted yet.
    private func countKeys() {
        let keys = world.keys()
        guard keys.lastSeen == lastSeen, world.frontPID() == frontPID else {
            startCountingKeys()
            return
        }
        let arrived = keys.typed &- (keys.secondsSinceLast < 0.06 ? 1 : 0)
        // Below zero when the count began with that newest key.
        let new = Int32(bitPattern: arrived &- countedKeys)
        guard new > 0 else { return }
        missedKeys += Int(new)
        countedKeys = arrived
    }

    // MARK: - Changing the keyboard

    /// Off for anyone who prefers it:
    /// `defaults write com.phamhungtien.phtv StandInTyping -bool NO`
    static let defaultsKey = "StandInTyping"
    static let loanKey = "StandInLoan"

    private var isAllowed: Bool {
        world.defaults.object(forKey: Self.defaultsKey) as? Bool ?? true
    }

    private func begin() {
        tidying?.cancel()
        tidyUpNow()
        guard loan == nil, let inputType = world.inputType(), let layout = usableLayout else {
            waitsUntil = world.uptime() + Self.waitAfterRefusal
            return
        }

        let method = PHTVSystemVietnameseInputMethod.identifier
        let modes = PHTVSystemVietnameseInputMethod.modes(forInputType: inputType).map(\.rawValue)
        let isMethodOn = control.isEnabled(method)
        let mode = modes.first { isMethodOn && control.isEnabled($0) } ?? modes[0]
        let turnedOn = [method, mode].filter { !control.isEnabled($0) }
        remember(Loan(mode: mode, layout: layout.identifier, turnedOn: turnedOn))
        guard turnedOn.allSatisfy({ control.setEnabled($0, true) }) else {
            giveUp(reason: "macOS did not turn it on")
            return
        }
        timesUsed += 1
        giveKeyboard(reason: wasAskedFor ? "the user asked" : "macOS withholds the keys")
    }

    /// The input method of macOS types on the U.S. keyboard, so on any other
    /// one the letters would come out wrong.
    private var usableLayout: PHTVInputSourceDescriptor? {
        control.current().flatMap { $0.isInputMethod || !control.hasUSLetters($0.identifier) ? nil : $0 }
    }

    private func giveKeyboard(reason: String) {
        guard let mode = loan?.mode else { return }
        isChanging = true
        change = Task {
            await waitBetweenKeys()
            // Quitting or locking the screen may come in between.
            let outcome = await world.takeKeyboard(
                { loan?.mode == mode && control.select(mode) },
                { if let loan { _ = selectLayout(loan) } })
            isChanging = false
            startCountingKeys()
            guard loan?.mode == mode else { return }
            switch outcome {
            case .taken where control.current()?.identifier == mode:
                phase = .typing
                world.keyboardChanged()
                log("\(mode) types for PHTV: \(reason)")
            case .leftField:
                phase = .resting
                waitsUntil = world.uptime() + Self.waitAfterTab
                log("the user went on to another field")
            case .taken, .refused:
                giveUp(reason: "macOS did not select it")
            }
            check()
        }
    }

    /// Right after a key the next one is still a moment away.
    private func waitBetweenKeys() async {
        for _ in 0..<60 {
            let since = world.keys().secondsSinceLast
            if since >= 0.03 { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    /// Back to the plain keyboard for a while: a password, or an app that
    /// takes the keys as they are.
    private func rest() {
        guard let loan else { return }
        _ = selectLayout(loan)
        missedKeys = 0
        phase = .resting
        world.keyboardChanged()
        log("rests in this field")
    }

    private func giveUp(reason: String) {
        waitsUntil = world.uptime() + Self.waitAfterRefusal
        end(reason: "gave up, \(reason)")
    }

    private func end(reason: String) {
        guard let loan else { return }
        if control.current()?.identifier == loan.mode { _ = selectLayout(loan) }
        phase = .off
        wasAskedFor = false
        missedKeys = 0
        world.keyboardChanged()
        log("done: \(reason)")
        tidying = Task {
            try? await Task.sleep(for: world.tidiesAfter)
            guard !Task.isCancelled else { return }
            tidyUpNow()
        }
    }

    private func selectLayout(_ loan: Loan) -> Bool {
        if control.select(loan.layout) { return true }
        guard let layout = control.latinLayout(), !layout.isInputMethod else { return false }
        return control.select(layout.identifier)
    }

    /// Waits until the keyboard has changed hands and everything is tidy.
    func settle() async {
        await change?.value
        await tidying?.value
    }

    /// Turns off what was off before and forgets the loan. The user may have
    /// chosen another mode of the same input method, which then stays on.
    private func tidyUpNow() {
        tidying = nil
        guard phase == .off, let loan else { return }
        let current = control.current()?.identifier ?? ""
        for source in loan.turnedOn.reversed() where !current.hasPrefix(source) {
            _ = control.setEnabled(source, false)
        }
        remember(nil)
    }

    /// Before the Mac locks, sleeps or changes users, and when PHTV quits.
    func handBackNow(reason: String) {
        tidying?.cancel()
        guard let loan else { return }
        if control.current()?.identifier == loan.mode { _ = selectLayout(loan) }
        phase = .off
        wasAskedFor = false
        missedKeys = 0
        world.keyboardChanged()
        tidyUpNow()
        log("done: \(reason)")
    }

    /// PHTV ended without handing back, for example in a crash.
    func handBackEarlierLoan() {
        guard loan == nil, let data = world.defaults.data(forKey: Self.loanKey) else { return }
        loan = try? JSONDecoder().decode(Loan.self, from: data)
        if loan == nil { world.defaults.removeObject(forKey: Self.loanKey) }
        handBackNow(reason: "left over from an earlier run")
    }

    private func remember(_ loan: Loan?) {
        self.loan = loan
        if let loan, let data = try? JSONEncoder().encode(loan) {
            world.defaults.set(data, forKey: Self.loanKey)
        } else {
            world.defaults.removeObject(forKey: Self.loanKey)
        }
    }

    // MARK: - Menu

    enum Offer: Equatable {
        case begin
        case stop
    }

    /// What the menu offers while the keys are withheld; nil when there is
    /// nothing to do.
    var offer: Offer? {
        if phase == .typing { return .stop }
        guard world.keysAreWithheld(), world.inputType() != nil, usableLayout != nil else { return nil }
        guard loan != nil || missedKeys >= PHTVStandInPolicy.missedKeysToBegin else { return nil }
        let place = world.place()
        return place.field == .password || place.app == .prompt ? nil : .begin
    }

    func userAskedToBegin() {
        guard !isChanging, offer == .begin else { return }
        wasAskedFor = true
        waitsUntil = 0
        if phase == .off { begin() } else { giveKeyboard(reason: "the user asked") }
    }

    func userAskedToStop() {
        guard phase == .typing, let loan else { return }
        _ = selectLayout(loan)
        phase = .declined
        world.keyboardChanged()
        log("the user stopped it")
    }

    // MARK: - Reports

    var reportDescription: String {
        guard timesUsed > 0 || loan != nil else { return "Chưa dùng" }
        let state = switch phase {
        case .off: "đang tắt"
        case .typing: "đang gõ"
        case .resting: "đang nghỉ"
        case .declined: "người dùng đã đổi bàn phím"
        }
        return "\(state), đã dùng \(timesUsed) lần" + (waitsUntil > 0 ? ", macOS không cho" : "")
    }

    private func log(_ message: String) {
        PHTVPublicLog.runtime.notice("[StandIn] \(message, privacy: .public)")
    }
}
