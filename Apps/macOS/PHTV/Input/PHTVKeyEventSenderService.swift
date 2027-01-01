//
//  PHTVKeyEventSenderService.swift
//  PHTV
//
//  Makes key events and posts them to the app that gets the keys.
//
//  Made from OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import CoreGraphics
import Foundation
import os

/// A key the user pressed that has to reach the app after PHTV changed the text
/// before it.
struct PHTVPressedKey {
    /// The key, and its place on a US keyboard, which is what the engine knows.
    let code: CGKeyCode
    let engineCode: CGKeyCode
    let flags: CGEventFlags
    /// What it writes. Nil for Return, Tab or an arrow, and for a shortcut.
    let character: UInt16?

    init(_ event: CGEvent, engineCode: CGKeyCode, flags: CGEventFlags) {
        code = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
        self.engineCode = engineCode
        self.flags = flags
        character = Self.character(of: event, engineCode: engineCode, flags: flags)
    }

    /// The flags of a key for the engine. Caps Lock leaves signs and digits as
    /// they are.
    static func isShifted(_ code: CGKeyCode, flags: CGEventFlags) -> Bool {
        flags.contains(.maskShift) || flags.contains(.maskAlphaShift) && isLetterKey(code)
    }

    private static func character(of event: CGEvent, engineCode: CGKeyCode, flags: CGEventFlags) -> UInt16? {
        guard !flags.hasOtherModifier else { return nil }
        let character = EngineMacroKeyMap.character(
            for: UInt32(engineCode) | (isShifted(engineCode, flags: flags) ? EngineBitMask.caps : 0))
        guard character != 0 else { return nil }
        // Letters are those of the engine. Signs are on other keys on other
        // keyboards.
        return isLetterKey(engineCode) ? character : ownCharacter(of: event) ?? character
    }

    /// What the event itself writes, whatever keyboard it comes from.
    static func ownCharacter(of event: CGEvent) -> UInt16? {
        var length = 0
        var units = [UniChar](repeating: 0, count: 4)
        event.keyboardGetUnicodeString(maxStringLength: units.count, actualStringLength: &length, unicodeString: &units)
        return length == 1 && units[0] >= 0x20 && units[0] != 0x7F ? units[0] : nil
    }
}

enum PHTVKeyEventSenderService {
    // MARK: - The app that gets the keys

    /// How events reach the app at hand. Set before anything is sent there.
    struct Target: Sendable {
        var app = PHTVCompatibilityProfileResolver.resolve(forBundleId: nil)
        var keyboardType: Int64 = 0
        /// Goes in at the lowest level for once, see `isNotionCodeBlock`.
        var postsToHIDTap = false
        fileprivate var tapProxy: UInt = 0
    }

    private static let current = OSAllocatedUnfairLock(initialState: Target())

    static var target: Target { current.withLock { $0 } }

    static func use(_ target: PHTVKeyTarget, for event: CGEvent, proxy: CGEventTapProxy) {
        let next = Target(
            app: target.app, keyboardType: event.getIntegerValueField(.keyboardEventKeyboardType),
            tapProxy: UInt(bitPattern: UnsafeRawPointer(proxy)))
        current.withLock { $0 = next }
        PHTVCliRuntimeStateService.applyProfile(target.app.cliProfileCode.map(PHTVCliProfileService.profile(forCode:)))
        if !target.app.isCliTarget { PHTVCliRuntimeStateService.resetSpeedState() }
    }

    static func postToHIDTapOnce() { current.withLock { $0.postsToHIDTap = true } }

    // MARK: - Posting

    /// A source of its own: keys the user holds down do not change what PHTV
    /// types.
    private static let source = OSAllocatedUnfairLock<CGEventSource?>(uncheckedState: nil)

    static func initializeEventSource() {
        source.withLockUnchecked { $0 = CGEventSource(stateID: .privateState) }
    }

    #if PHTV_TEST_HOST
    /// Takes the events of a test instead of the app in front.
    static let testReceiver = OSAllocatedUnfairLock<((CGEvent) -> Void)?>(uncheckedState: nil)
    #endif

    private static func post(_ event: CGEvent) {
        #if PHTV_TEST_HOST
        if let receive = testReceiver.withLockUnchecked({ $0 }) { return receive(event) }
        #endif
        let target = target
        if target.app.shouldPostToHIDTap || target.postsToHIDTap {
            event.post(tap: .cghidEventTap)
        } else if !target.app.isCliTarget, let proxy = OpaquePointer(bitPattern: target.tapProxy) {
            // In order with the keys of the user.
            event.tapPostEvent(proxy)
        } else {
            event.post(tap: .cgSessionEventTap)
        }
    }

    /// A key that goes down and up again.
    private static func events(
        _ key: CGKeyCode, adding flags: CGEventFlags, writing text: ArraySlice<UInt16>?, source: CGEventSource
    ) -> (down: CGEvent, up: CGEvent)? {
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false) else { return nil }
        let flags = modifiers(of: down, adding: flags)
        let keyboardType = target.keyboardType
        for event in [down, up] {
            event.flags = flags
            event.setIntegerValueField(.eventSourceUserData, value: EventSourceMarker.phtv)
            if keyboardType != 0 { event.setIntegerValueField(.keyboardEventKeyboardType, value: keyboardType) }
            text?.withUnsafeBufferPointer { units in
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units.baseAddress)
            }
        }
        return (down, up)
    }

    /// The modifiers of a new event are those asked for and no others. A source
    /// goes on with those of the last key it posted: after Option and an arrow,
    /// the next Backspace would delete a whole word.
    ///
    /// Everything else stays as macOS made it. One bit says that the event comes
    /// from a program. PHTV types text on the key "a", and without that bit it
    /// was the "a" the user had not let go of yet, repeating: macOS kept it for
    /// its menu of accents, and the Backspaces took a letter too many.
    static func modifiers(of event: CGEvent, adding flags: CGEventFlags) -> CGEventFlags {
        let modifiers = CGEventFlags(rawValue: PHTVModifier.allFlags | PHTVModifier.allSides).union(.maskAlphaShift)
        return event.flags.subtracting(modifiers).union(flags).union(.maskNonCoalesced)
    }

    private static func press(_ key: CGKeyCode, adding flags: CGEventFlags = []) {
        // For the same reason a key with modifiers has a source to itself.
        guard let source = flags.isEmpty ? source.withLockUnchecked({ $0 }) : CGEventSource(stateID: .privateState),
              let events = events(key, adding: flags, writing: nil, source: source) else { return }
        post(events.down)
        post(events.up)
    }

    /// The events that write a text. TeXstudio takes no more than one character
    /// each: the text in one piece would be lost after the old one is deleted
    /// (issue #224).
    static func textEvents(_ text: [UInt16], source: CGEventSource, bundleId: String?) -> [(down: CGEvent, up: CGEvent)] {
        let length = PHTVAppDetectionService.needsSingleUnitUnicodeEvents(bundleId) ? 1 : text.count
        var pairs: [(down: CGEvent, up: CGEvent)] = []
        var offset = 0
        while offset < text.count {
            // Never half an emoji.
            let count = text.withUnsafeBufferPointer {
                PHTVTextOutputEncoder.unicodeChunkLength(in: $0, offset: offset, maximumCount: length)
            }
            guard let events = events(0, adding: [], writing: text[offset..<(offset + count)], source: source) else { break }
            pairs.append(events)
            offset += count
        }
        return pairs
    }

    private static func write(_ text: [UInt16]) {
        guard let source = source.withLockUnchecked({ $0 }) else { return }
        for events in textEvents(text, source: source, bundleId: target.app.bundleId) {
            post(events.down)
            post(events.up)
        }
    }

    // MARK: - Letters of two characters

    /// In some code tables a letter can be two characters. How many each of the
    /// letters before the cursor has, so that a Backspace takes all of it.
    private static let lengths = OSAllocatedUnfairLock(initialState: [Int32]())

    static func forgetLetterLengths() { lengths.withLock { $0.removeAll(keepingCapacity: true) } }

    /// - Parameter length: nil in a code table where every letter has one.
    static func noteLetter(length: Int32?) {
        guard let length else { return }
        lengths.withLock { $0.append(length) }
    }

    /// Whether one Backspace leaves half of the last letter.
    private static func takesTwoBackspaces(codeTable: Int32, app: () -> PHTVCompatibilityProfile = { target.app }) -> Bool {
        guard EngineInputClassification.isDoubleCodeTable(codeTable),
              let length = lengths.withLock({ $0.popLast() }), length > 1 else { return false }
        // Accents of their own go with their letter in many apps.
        guard codeTable == Int32(CodeTable.unicodeComposite.toIndex()) else { return true }
        let app = app()
        return !app.containsUnicodeCompound && !app.isCliTarget
    }

    /// Follows a key that reaches the app as it is.
    /// - Parameters:
    ///   - kind: a `HookKeyKind`.
    ///   - app: has to be found out first, so only asked for where it matters.
    static func follow(_ kind: Int32, codeTable: Int32, app: @autoclosure () -> PHTVCompatibilityProfile) {
        guard EngineInputClassification.isDoubleCodeTable(codeTable) else { return }
        switch kind {
        case HookKeyKind.wordBreak.rawValue: forgetLetterLengths()
        case HookKeyKind.letter.rawValue: noteLetter(length: 1)
        case HookKeyKind.delete.rawValue: if takesTwoBackspaces(codeTable: codeTable, app: app) { press(KeyCode.delete) }
        default: break
        }
    }

    // MARK: - Deleting

    static func sendBackspace() {
        let codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        press(KeyCode.delete)
        if takesTwoBackspaces(codeTable: codeTable) { press(KeyCode.delete) }
    }

    /// Selects the last letter, which also drops what an app suggests after it.
    static func selectLastLetter() {
        let codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        press(KeyCode.leftArrow, adding: .maskShift)
        if takesTwoBackspaces(codeTable: codeTable) { press(KeyCode.leftArrow, adding: .maskShift) }
    }

    static func deleteSelection() { press(KeyCode.delete) }

    /// Deletes letters before the cursor.
    /// - Parameter gapUs: waits before each one, for editors that drop events
    ///   that come close together, and once more so that the text that follows
    ///   does not overtake the last one.
    static func sendBackspaces(_ count: Int32, gapUs: UInt32? = nil) {
        guard count > 0 else { return }
        if let gapUs {
            for _ in 0..<count {
                usleep(gapUs)
                sendBackspace()
            }
            usleep(gapUs)
        } else if target.app.isCliTarget {
            typeInTerminal(count: Int(count), isDeleting: true) { _ in sendBackspace() }
        } else {
            let gapUs = gapBetweenBackspaces(count)
            for _ in 0..<count {
                sendBackspace()
                if gapUs > 0 { usleep(gapUs) }
            }
            // A single Backspace can still be behind the key typed just before
            // it, so the text waits at least two steps in all.
            if gapUs > 0, count < 2 { usleep(gapUs) }
        }
    }

    /// Longest time one replacement may hold the keyboard tap while pacing.
    private static let maxPacedBackspaceTotalUs: UInt32 = 300_000

    /// Some editors apply a burst of Backspaces late, after the text behind it.
    private static func gapBetweenBackspaces(_ count: Int32) -> UInt32 {
        let delayMs = PHTVAppDetectionService.pacedReplacementDelayMs(target.app.bundleId)
        return min(UInt32(delayMs) * 1000, maxPacedBackspaceTotalUs / UInt32(max(count, 2)))
    }

    // MARK: - Writing

    /// Writes a text in as few events as the app takes. The lengths of its
    /// letters are for the caller to note.
    static func sendText(_ text: [UInt16]) {
        guard !text.isEmpty else { return }
        guard target.app.isCliTarget else { return write(text) }
        let limit = PHTVCliRuntimeStateService.scaledProfile().profile.textChunkSize
        var chunks: [[UInt16]] = []
        var offset = 0
        while offset < text.count {
            let count = text.withUnsafeBufferPointer {
                PHTVTextOutputEncoder.unicodeChunkLength(in: $0, offset: offset, maximumCount: limit)
            }
            chunks.append(Array(text[offset..<(offset + count)]))
            offset += count
        }
        typeInTerminal(count: chunks.count, isDeleting: false) { write(chunks[$0]) }
    }

    /// Writes letters of the engine one by one, with the key itself where a
    /// letter has one.
    static func sendLetters(_ letters: [UInt32], gapUs: UInt32 = 0) {
        guard !letters.isEmpty else { return }
        guard !target.app.isCliTarget else {
            return typeInTerminal(count: letters.count, isDeleting: false) { sendLetter(letters[$0]) }
        }
        for (index, letter) in letters.enumerated() {
            if index > 0, gapUs > 0 { usleep(gapUs) }
            sendLetter(letter)
        }
    }

    private static func sendLetter(_ data: UInt32) {
        let codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        guard let letter = PHTVTextOutputEncoder.item(data, codeTable: codeTable) else { return }
        noteLetter(length: letter.syncKeyLength)
        if data & (EngineBitMask.charCode | EngineBitMask.pureCharacter) == 0 {
            press(CGKeyCode(truncatingIfNeeded: data), adding: data & EngineBitMask.caps != 0 ? .maskShift : [])
        } else {
            var units: [UInt16] = []
            letter.append(to: &units)
            let isOneText = data & EngineBitMask.pureCharacter != 0 || codeTable == Int32(CodeTable.unicodeComposite.toIndex())
            if isOneText { write(units) } else { units.forEach { write([$0]) } }
        }
    }

    /// Types a key that was held back the way it was pressed: Shift+Return is
    /// a new line where Return alone sends the message.
    static func sendKey(_ key: PHTVPressedKey) {
        press(key.code, adding: key.flags.intersection([.maskShift, .maskControl, .maskAlternate, .maskCommand, .maskAlphaShift]))
        guard EngineInputClassification.isDoubleCodeTable(PHTVEngineRuntimeFacade.currentCodeTable()) else { return }
        if key.character != nil { noteLetter(length: 1) } else { forgetLetterLengths() }
    }

    /// Something that a suggestion after the cursor gives way to. It is deleted
    /// together with the letters before it.
    static func sendEmptyCharacter() {
        if EngineInputClassification.isDoubleCodeTable(PHTVEngineRuntimeFacade.currentCodeTable()) { noteLetter(length: 1) }
        let bundleId = PHTVAppContextService.currentFrontmostBundleId()
        // A narrow space, or nothing at all where a space ends the suggestion.
        write([PHTVAppDetectionService.needsNiceSpace(bundleId) ? 0x200C : 0x202F])
    }

    static func sendPasteShortcut() -> Bool {
        guard let source = CGEventSource(stateID: .privateState),
              let command = events(KeyCode.leftCommand, adding: .maskCommand, writing: nil, source: source),
              let paste = events(KeyCode.vKey, adding: .maskCommand, writing: nil, source: source) else { return false }
        command.up.flags = []
        [command.down, paste.down, paste.up, command.up].forEach(post)
        return true
    }

    // MARK: - Terminals

    /// Programs in a terminal read keys as bytes and can take a burst of them
    /// for one key. So they come one by one, slower when the user is fast, and
    /// the next key of the user waits until all of them are there.
    private static func typeInTerminal(count: Int, isDeleting: Bool, _ type: (Int) -> Void) {
        typealias Terminal = PHTVCliRuntimeStateService
        let (profile, factor) = Terminal.scaledProfile()
        func scaled(_ delay: UInt64) -> UInt64 { PHTVTimingService.scaleDelayMicroseconds(delay, factor: factor) }
        let gap = scaled(isDeleting ? profile.backspaceDelayUs : profile.textDelayUs)
        let wait = isDeleting ? scaled(profile.waitAfterBackspaceUs) : 0
        let hold = scaled(profile.postSendBlockUs) + gap * UInt64(isDeleting ? count : count - 1) + wait

        Terminal.scheduleBlock(forMicroseconds: hold, nowMachTime: mach_absolute_time())
        if isDeleting, factor > 1.05 { usleep(PHTVTimingService.clampToUseconds(scaled(4000))) }
        for index in 0..<count {
            type(index)
            if gap > 0, isDeleting || index + 1 < count { usleep(PHTVTimingService.clampToUseconds(gap)) }
        }
        if wait > 0 { usleep(PHTVTimingService.clampToUseconds(wait)) }
        Terminal.scheduleBlock(forMicroseconds: hold, nowMachTime: mach_absolute_time())
    }
}
