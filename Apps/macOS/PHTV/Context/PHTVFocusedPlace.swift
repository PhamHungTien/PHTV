//
//  PHTVFocusedPlace.swift
//  PHTV
//
//  Where the user types: an ordinary text, an address bar, a search field, a
//  terminal in an editor, a spreadsheet or a code block on a web page.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

@preconcurrency import ApplicationServices
import Foundation
import os

/// What a correction has to know about the field that gets the keys. Never
/// what is typed there.
struct PHTVPlace: Equatable, Sendable {
    /// The app that the focused element belongs to.
    var bundleId: String?
    /// Spotlight, or a search field that works like it.
    var isSearchField = false
    /// A text of several lines, or a field in a web page. Only spreadsheets and
    /// the like complete there what is typed.
    var isPlainText = false
    /// An address bar completes what is typed with the rest of an earlier
    /// address, which the first Backspace would take instead of a letter.
    var isAddressBar = false
    var isTerminalPanel = false
    /// Claude Code redraws its prompt after every key and needs more time
    /// between them than a shell.
    var isClaudeCodeSession = false
    /// The cursor can enter a code block there and leave it in one element.
    var isNotion = false
    /// The editor of a code block drops deletions that come fast, so it gets a
    /// treatment that would spoil any other text. Never true elsewhere.
    var isNotionCodeBlock = false
    var isGoogleSheets = false
    var isZalo = false
    /// A browser that puts in the Text Replacements of macOS itself.
    var appliesTextReplacements = false
}

/// Asks Accessibility what has the focus, and remembers the answer until the
/// focus may be somewhere else.
///
/// An app answers when it has time. A key that waits for that comes late, and
/// while the app is still busy with the letter before, every key does: fast
/// typists then see PHTV fall behind. So the question goes out in the
/// background with the first key at a new place, and the answer is there before
/// the first correction needs it. After that it is only brought up to date.
enum PHTVFocusedPlace {
    private struct Seen: Sendable {
        var place = PHTVPlace()
        var element: AXUIElement?
        /// Whether the element is part of a web page, if that could be found out.
        var isInPage: Bool?
        var title: String?
        var startedAt: UInt64 = 0
        /// The app had not moved the focus for long, and may have named the
        /// element that had it before.
        var isEarly = false

        func taken(at time: UInt64, isEarly: Bool) -> Seen {
            var seen = self
            seen.startedAt = time
            seen.isEarly = isEarly
            return seen
        }
    }

    private struct Memory: Sendable {
        /// Goes up whenever the focus may have moved.
        var moves = 0
        var movedAt: UInt64 = 0
        var seen: Seen?
        /// Looks since then that found no address bar.
        var vainLooks = 0
        /// The look that is under way. Empties when it ends.
        var look: DispatchGroup?
    }

    private static let memory = OSAllocatedUnfairLock(uncheckedState: Memory())
    /// A look at a new place does not wait for one at the last.
    private static let queue = DispatchQueue(label: "com.phamhungtien.phtv.focus", qos: .userInteractive, attributes: .concurrent)

    private static let lookAgainMs: UInt64 = 150
    /// Once the focus has settled only a page could still move it by itself.
    private static let lookAgainWhenSettledMs: UInt64 = 2000
    private static let settledAfterMs: UInt64 = 1000
    /// For as long a browser can still name the element that had the focus.
    private static let earlyMs: UInt64 = 250
    private static let vainLooksLimit = 3

    #if PHTV_TEST_HOST
    /// Looks in the place of Accessibility, as slowly as the test wants. In a
    /// struct, because a closure gets wrapped once more with every access to the
    /// lock, until the stack is full.
    struct TestEyes: Sendable { let look: @Sendable (String?) -> PHTVPlace? }
    static let testEyes = OSAllocatedUnfairLock<TestEyes?>(initialState: nil)
    #endif

    private static var mayLook: Bool {
        #if PHTV_TEST_HOST
        if testEyes.withLock({ $0 != nil }) { return true }
        #endif
        return PHTVAXQueryGate.isPermitted
    }

    // MARK: - When the focus moves

    /// The focus may be somewhere else now: a click, another app, a shortcut.
    static func forget() {
        memory.withLockUnchecked {
            $0.moves += 1
            $0.movedAt = mach_absolute_time()
            $0.seen = nil
            $0.vainLooks = 0
            $0.look = nil
        }
    }

    private static let lastModifiers = OSAllocatedUnfairLock(initialState: CGEventFlags())
    private static let shortcutModifiers: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate]

    /// Whether the focus may be somewhere else after this key.
    static func movesFocus(_ code: CGKeyCode, flags: CGEventFlags) -> Bool {
        !flags.isDisjoint(with: shortcutModifiers) || EngineInputClassification.isNavigationKey(code)
            || [KEY_TAB, KEY_RETURN, KEY_ENTER, KEY_ESC].contains(code)
    }

    /// Call this after the key had its effect: Return still belongs to the
    /// field it is pressed in.
    static func keyPassed(_ code: CGKeyCode, flags: CGEventFlags) {
        if movesFocus(code, flags: flags) { forget() }
    }

    /// Modifiers go down before a shortcut that opens a search field, and some
    /// launchers open with one of them alone.
    static func modifiersChanged(_ flags: CGEventFlags) {
        let now = flags.intersection(shortcutModifiers)
        let isNews = lastModifiers.withLock { last in
            defer { last = now }
            return last != now
        }
        if isNews { forget() }
    }

    // MARK: - Asking

    /// For every key that writes something. Never waits.
    static func prepare(in bundleId: String?) {
        guard mayLook else { return }
        let now = mach_absolute_time()
        let isDue = memory.withLockUnchecked { memory in
            guard memory.look == nil else { return false }
            guard let seen = memory.seen else { return true }
            let isSettled = PHTVTimingService.elapsedMs(from: memory.movedAt, to: seen.startedAt) >= settledAfterMs
            let changesOnItsOwn = seen.place.isSearchField || seen.place.isNotion
            return PHTVTimingService.elapsedMs(from: seen.startedAt, to: now)
                >= (isSettled && !changesOnItsOwn ? lookAgainWhenSettledMs : lookAgainMs)
        }
        if isDue { _ = startLook(in: bundleId) }
    }

    /// Whether `current` would answer at once.
    static func isKnown(in bundleId: String?) -> Bool {
        guard mayLook else { return true }
        let known = memory.withLockUnchecked { $0 }
        return known.seen.map { !isDoubtful($0, in: bundleId, vainLooks: known.vainLooks) } ?? false
    }

    /// For a key that changes the text before it. The answer is mostly there
    /// already. Otherwise the key waits, but not for long.
    /// - Parameter isTyping: nothing goes wrong on screen when this is false
    ///   and the browser did not answer in time.
    static func current(in bundleId: String?, isTyping: Bool = true) -> PHTVPlace {
        let nowhere = PHTVPlace(bundleId: PHTVAppContextService.currentFrontmostBundleId())
        guard mayLook else { return nowhere }
        let known = memory.withLockUnchecked { $0 }
        if let seen = known.seen, !isDoubtful(seen, in: bundleId, vainLooks: known.vainLooks) { return seen.place }

        // Right after a change of focus a browser is often still busy. Not
        // seeing the address bar there lets its completion swallow the first
        // Backspace: "dd" is "dđ".
        let isPatient = isTyping && known.seen == nil && PHTVAppDetectionService.isBrowserApp(bundleId)
        let deadline = DispatchTime.now() + .milliseconds(isPatient ? 250 : 60)
        for _ in 0..<2 {
            guard startLook(in: bundleId).wait(timeout: deadline) == .success else { break }
            // Nothing is there if the focus moved while the look went on.
            if let seen = memory.withLockUnchecked({ $0.seen }) { return seen.place }
        }
        return memory.withLockUnchecked { $0.seen }?.place ?? nowhere
    }

    /// What was seen last, even if the focus has moved since. For reports.
    static var lastBundleId: String? { lastOwner.withLock { $0 } }
    private static let lastOwner = OSAllocatedUnfairLock<String?>(initialState: nil)

    /// An answer that could do harm if it is no longer right.
    /// - Parameter bundleId: the app that the key goes to.
    private static func isDoubtful(_ seen: Seen, in bundleId: String?, vainLooks: Int) -> Bool {
        let place = seen.place
        if place.isSearchField {
            return PHTVTimingService.elapsedMs(from: seen.startedAt, to: mach_absolute_time()) >= lookAgainMs
        }
        guard seen.isEarly, vainLooks < vainLooksLimit else { return false }
        // Maybe the element that had the focus before: in another app, or the
        // page that an address bar took it from.
        let isElsewhere = place.bundleId != nil && place.bundleId != bundleId
        return isElsewhere || !place.isAddressBar && PHTVAppDetectionService.isBrowserApp(bundleId)
    }

    /// - Returns: a group that is empty as soon as the look is over.
    private static func startLook(in bundleId: String?) -> DispatchGroup {
        let (look, known, isNew) = memory.withLockUnchecked { memory in
            if let look = memory.look { return (look, memory, false) }
            let look = DispatchGroup()
            look.enter()
            memory.look = look
            return (look, memory, true)
        }
        guard isNew else { return look }
        queue.async {
            let startedAt = mach_absolute_time()
            // An app that does not answer is a place, too. Nothing is known
            // about it, and it is asked again after a while.
            let seen = (Self.look(in: bundleId, after: known.seen) ?? known.seen ?? Seen())
                .taken(at: startedAt, isEarly: PHTVTimingService.elapsedMs(from: known.movedAt, to: startedAt) < earlyMs)
            lastOwner.withLock { $0 = seen.place.bundleId }
            memory.withLockUnchecked {
                // The user is somewhere else by now.
                guard $0.moves == known.moves else { return }
                $0.look = nil
                $0.seen = seen
                if !seen.place.isAddressBar { $0.vainLooks += 1 }
            }
            look.leave()
        }
        return look
    }

    // MARK: - Looking

    private static let webArea = "AXWebArea"
    private static let labels = [
        kAXTitleAttribute, kAXDescriptionAttribute, kAXRoleDescriptionAttribute, kAXIdentifierAttribute, kAXHelpAttribute,
        kAXSubroleAttribute, kAXPlaceholderValueAttribute,
    ]

    /// Nil when the app did not answer.
    private static func look(in eventBundleId: String?, after last: Seen?) -> Seen? {
        #if PHTV_TEST_HOST
        if let eyes = testEyes.withLock({ $0 }) { return eyes.look(eventBundleId).map { Seen(place: $0) } }
        #endif
        let patience: Float = last == nil && PHTVAppDetectionService.isBrowserApp(eventBundleId) ? 0.25 : PHTVAX.keyTimeout
        guard let focused = PHTVAX.focusedElement(timeout: patience) else { return nil }
        let owner = PHTVAX.pid(of: focused)
        guard owner != 0 else { return nil }
        let field = PHTVAX.read(focused, labels + [kAXRoleAttribute, kAXParentAttribute])

        var seen = Seen(element: focused)
        var place = PHTVPlace(bundleId: PHTVCacheStateService.bundleIdFromPID(owner, skipAccessibility: false))
        place.isSearchField = isSearchField(field, bundleId: place.bundleId)
        let bundleId = PHTVAppContextService.effectiveBundleId(
            eventTarget: eventBundleId, focused: place.bundleId, spotlightActive: place.isSearchField)
        let app = PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
        // The way up from an element is long and stays as it is.
        let same = last.flatMap { last in last.element.map { CFEqual($0, focused) } == true ? last : nil }

        if app.isTerminalApp || app.isIDEApp {
            seen.title = PHTVAX.focusedWindow().flatMap { PHTVAX.string($0, kAXTitleAttribute) }
            place.isTerminalPanel = app.isIDEApp && (same?.place.isTerminalPanel ?? isTerminal(field, windowTitle: seen.title))
            place.isClaudeCodeSession = (app.isTerminalApp || place.isTerminalPanel)
                && (PHTVAppDetectionService.containsClaudeCodeKeyword(seen.title)
                    || (same?.place.isClaudeCodeSession ?? isClaudeCode(field)))
        }
        if !app.isTerminalApp, !app.showsNoSuggestions {
            seen.isInPage = same?.isInPage ?? isInPage(field)
            place.isPlainText = field[kAXRoleAttribute] == kAXTextAreaRole || seen.isInPage == true
        }
        if app.isBrowser {
            let isNamed = labels.prefix(4).contains { namesAddressBar(field[$0], bundleId: bundleId) }
            place.isAddressBar = isAddressBar(
                role: field[kAXRoleAttribute], isNamed: isNamed,
                // A form on a page has fields for an address, too.
                isInPage: seen.isInPage == true && !(isNamed && PHTVAppDetectionService.drawsItselfAsPage(bundleId)),
                isStrict: app.needsStrictAddressBarDetection)
            lookAtPage(&seen, place: &place, bundleId: bundleId, isNamed: isNamed)
        }
        if app.isNotionApp || place.isNotion {
            place.isNotion = true
            place.isNotionCodeBlock = isCodeBlock(focused, isNotionApp: app.isNotionApp)
        }
        seen.place = place
        return seen
    }

    /// Spotlight, and fields that say they are for searching. They drop the
    /// keys that a program sends, so their text is changed through
    /// Accessibility. Browsers have a treatment of their own, and what is built
    /// like a browser takes keys everywhere.
    private static func isSearchField(_ field: PHTVAX.Attributes, bundleId: String?) -> Bool {
        if bundleId == Bundle.main.bundleIdentifier { return false }
        if bundleId?.hasPrefix("com.apple.Spotlight") == true { return true }
        let app = PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
        if app.isBrowser || app.showsNoSuggestions { return false }
        switch field[kAXRoleAttribute] {
        case "AXSearchField": return true
        case kAXTextFieldRole, kAXTextAreaRole:
            return [kAXSubroleAttribute, kAXIdentifierAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute]
                .contains { namesSearch(field[$0]) }
        default: return false
        }
    }

    static func namesSearch(_ label: String?) -> Bool {
        guard let label = label?.lowercased() else { return false }
        return ["search", "tìm", "filter", "lọc"].contains { label.contains($0) }
    }

    // MARK: - Pages and address bars

    /// Nil when the way up did not lead to a page or to a window.
    private static func isInPage(_ field: PHTVAX.Attributes) -> Bool? {
        if field[kAXRoleAttribute] == webArea { return true }
        var isInPage: Bool?
        // A message box of Facebook is some twenty levels down.
        _ = field.parent.map {
            PHTVAX.firstAncestor(of: $0, depth: 64, reading: [kAXRoleAttribute]) { element in
                switch element[kAXRoleAttribute] {
                case webArea: isInPage = true
                case kAXWindowRole, kAXSheetRole, kAXApplicationRole: isInPage = false
                default: return false
                }
                return true
            }
        }
        return isInPage
    }

    /// - Parameter isStrict: a field has to name itself. In Cốc Cốc the rows of
    ///   the search history and other fields look like an address bar.
    static func isAddressBar(role: String?, isNamed: Bool, isInPage: Bool, isStrict: Bool) -> Bool {
        if isInPage { return false }
        return isNamed || role == "AXComboBox" || !isStrict
    }

    private static func namesAddressBar(_ label: String?, bundleId: String?) -> Bool {
        guard let label else { return false }
        let names = ["Address", "Omnibox", "Location", "URL", "Địa chỉ"]
            + (PHTVAppDetectionService.isSafariApp(bundleId) ? ["Smart Search"] : [])
        return names.contains { label.range(of: $0, options: .caseInsensitive) != nil }
    }

    /// What depends on the page that the window shows.
    private static func lookAtPage(_ seen: inout Seen, place: inout PHTVPlace, bundleId: String?, isNamed: Bool) {
        guard PHTVAppDetectionService.showsWebPages(bundleId), let window = PHTVAX.focusedWindow() else { return }
        typealias App = PHTVAppDetectionService
        let page = PHTVAX.read(window, [kAXDocumentAttribute, kAXTitleAttribute])
        let (address, title) = (page[kAXDocumentAttribute], page[kAXTitleAttribute])
        seen.title = title
        place.isZalo = App.isZaloContext(bundleId: bundleId, document: address, windowTitle: title)
        place.isGoogleSheets = App.isGoogleSheetsContext(bundleId: bundleId, document: address, windowTitle: title)
        // Chromium's address bar does not apply them, unlike its web pages, so
        // PHTV expands the shortcut there (issue #245).
        place.appliesTextReplacements = App.supportsNativeSystemTextReplacements(bundleId, document: address, windowTitle: title)
            && !(App.addressBarSkipsNativeTextReplacement(bundleId) && isNamed && seen.isInPage != true)
        if let address, !address.isEmpty {
            place.isNotion = PHTVNotionCodeBlockEvidence.isNotionWorkspaceURL(address)
        } else if title?.localizedCaseInsensitiveContains("notion") == true {
            place.isNotion = true
        } else if let element = seen.element {
            // Firefox names the address on the page itself, not on its window.
            place.isNotion = PHTVAX.firstAncestor(of: element, depth: 14, reading: [kAXURLAttribute, kAXDocumentAttribute]) { element in
                PHTVNotionCodeBlockEvidence.isNotionWorkspaceURL(element[kAXURLAttribute])
                    || PHTVNotionCodeBlockEvidence.isNotionWorkspaceURL(element[kAXDocumentAttribute])
            }
        }
    }

    /// For those who want to know it right now, on the main thread.
    static var windowTitle: String? {
        PHTVAX.focusedWindow().flatMap { PHTVAX.string($0, kAXTitleAttribute) }
    }

    // MARK: - Terminals

    private static let names = [
        kAXDescriptionAttribute, kAXRoleDescriptionAttribute, kAXHelpAttribute, kAXTitleAttribute, kAXIdentifierAttribute,
    ]

    /// Whether an element, or something it is in, carries a name like this.
    private static func isNamed(_ field: PHTVAX.Attributes, _ isName: (String?) -> Bool) -> Bool {
        names.contains { isName(field[$0]) } || field.parent.map {
            PHTVAX.firstAncestor(of: $0, depth: 7, reading: names) { element in names.contains { isName(element[$0]) } }
        } == true
    }

    private static func isTerminal(_ field: PHTVAX.Attributes, windowTitle: String?) -> Bool {
        isNamed(field, PHTVAppDetectionService.namesTerminal)
            // A terminal in a window of its own.
            || windowTitle?.lowercased().hasPrefix("terminal") == true && PHTVAppDetectionService.namesTerminal(windowTitle)
    }

    private static func isClaudeCode(_ field: PHTVAX.Attributes) -> Bool {
        isNamed(field, PHTVAppDetectionService.containsClaudeCodeKeyword)
    }

    // MARK: - Code blocks in Notion

    private static let codeBlockTraces = [
        kAXRoleDescriptionAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXTitleAttribute, kAXIdentifierAttribute,
        "AXDOMIdentifier", kAXRoleAttribute, kAXSubroleAttribute, kAXPlaceholderValueAttribute,
    ]

    private static func isCodeBlock(_ element: AXUIElement, isNotionApp: Bool) -> Bool {
        // In Firefox the font is often the only trace of the code block.
        !isNotionApp && isMonospacedAtCursor(element)
            || PHTVAX.firstAncestor(of: element, depth: 14, reading: codeBlockTraces) { element in
                codeBlockTraces.contains { PHTVNotionCodeBlockEvidence.attributeIndicatesCodeBlock(element[$0]) }
            }
    }

    /// Notion writes code in a monospaced font and everything else in none.
    private static func isMonospacedAtCursor(_ element: AXUIElement) -> Bool {
        guard let selection = PHTVAX.range(element, kAXSelectedTextRangeAttribute), selection.location >= 0 else { return false }
        var letter = CFRange(location: max(0, selection.location - 1), length: 1)
        guard let range = AXValueCreate(.cfRange, &letter) else { return false }
        var copy: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element, kAXAttributedStringForRangeParameterizedAttribute as CFString, range, &copy) == .success,
              let copy, CFGetTypeID(copy) == CFAttributedStringGetTypeID() else { return false }
        let text = unsafeDowncast(copy, to: CFAttributedString.self)
        guard CFAttributedStringGetLength(text) > 0,
              let font = CFAttributedStringGetAttribute(
                  text, 0, kAXFontTextAttribute.takeUnretainedValue(), nil) as? NSDictionary else { return false }
        return PHTVNotionCodeBlockEvidence.fontIndicatesCodeBlock(
            name: font[kAXFontNameKey.takeUnretainedValue() as String] as? String,
            family: font[kAXFontFamilyKey.takeUnretainedValue() as String] as? String)
    }
}
