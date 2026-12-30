//
//  PHTVFocusedPlace.swift
//  PHTV
//
//  Places inside an app that need a treatment of their own: an address bar,
//  a terminal in an editor, a spreadsheet or a code block on a web page.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

@preconcurrency import ApplicationServices
import Foundation
import os

/// Asks Accessibility what has the focus, and remembers the answer for as long
/// as the user is likely to stay there.
enum PHTVFocusedPlace {
    private struct Answer {
        var value = false
        /// 0 when nothing is known.
        var askedAt: UInt64 = 0
        /// The element or page the answer is about.
        var element: AXUIElement?
        var page: Page?

        func age(at now: UInt64) -> UInt64 {
            askedAt > 0 ? PHTVTimingService.elapsedMs(from: askedAt, to: now) : .max
        }
    }

    private struct Answers {
        var addressBar = Answer()
        /// Keys after a change of focus that ask again when the answer was no.
        var addressBarProbes = addressBarProbeLimit
        var notionPage = Answer()
        var notionCodeBlock = Answer()
        var nativeReplacement = Answer()
        var nativeReplacementApp: String?
        var terminal = Answer()
        var claudeCode = Answer()
        var page = (value: Page(), askedAt: UInt64(0))
    }

    private static let answers = OSAllocatedUnfairLock(uncheckedState: Answers())
    private static let addressBarProbeLimit = 3

    private static func recall(_ answer: KeyPath<Answers, Answer>) -> Answer {
        answers.withLockUnchecked { $0[keyPath: answer] }
    }

    private static func remember(_ value: Bool, in answer: WritableKeyPath<Answers, Answer>,
                                 at now: UInt64, element: AXUIElement? = nil, page: Page? = nil) -> Bool {
        answers.withLockUnchecked { $0[keyPath: answer] = Answer(value: value, askedAt: now, element: element, page: page) }
        return value
    }

    /// The focus may be somewhere else now: a click, another app, a shortcut.
    static func forget() { answers.withLockUnchecked { $0 = Answers() } }

    private static var frontmostBundleId: String? { PHTVAppContextService.currentFrontmostBundleId() }

    // MARK: - The page in the window

    /// What the focused window shows. Never what is typed there.
    private struct Page: Equatable {
        var address: String?
        var title: String?
    }

    /// One key can ask several questions about the same page.
    private static let pageCacheMs: UInt64 = 100

    private static func page() -> Page {
        let now = mach_absolute_time()
        let known = answers.withLockUnchecked { $0.page }
        if known.askedAt > 0, PHTVTimingService.elapsedMs(from: known.askedAt, to: now) < pageCacheMs { return known.value }
        var page = Page()
        if let window = PHTVAX.focusedWindow() {
            let found = PHTVAX.read(window, [kAXDocumentAttribute, kAXTitleAttribute])
            page = Page(address: found[kAXDocumentAttribute], title: found[kAXTitleAttribute])
        }
        answers.withLockUnchecked { $0.page = (page, now) }
        return page
    }

    static var windowTitle: String? { page().title }

    static func isZalo(bundleId: String?) -> Bool {
        if PHTVAppDetectionService.isZaloApp(bundleId) { return true }
        guard PHTVAppDetectionService.showsWebPages(bundleId) else { return false }
        let page = page()
        return PHTVAppDetectionService.isZaloContext(bundleId: bundleId, document: page.address, windowTitle: page.title)
    }

    static func isGoogleSheets(bundleId: String?) -> Bool {
        guard PHTVAppDetectionService.showsWebPages(bundleId) else { return false }
        let page = page()
        return PHTVAppDetectionService.isGoogleSheetsContext(bundleId: bundleId, document: page.address, windowTitle: page.title)
    }

    // MARK: - Text Replacements of macOS

    /// Whether what is typed here gets the Text Replacements of macOS from the
    /// app itself.
    static func appliesNativeTextReplacements(bundleId: String?) -> Bool {
        guard let bundleId, !bundleId.isEmpty else { return false }
        guard PHTVAppDetectionService.isBrowserApp(bundleId) else {
            return PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId).supportsNativeSystemTextReplacements
        }
        let now = mach_absolute_time()
        let known = answers.withLockUnchecked { ($0.nativeReplacement, $0.nativeReplacementApp) }
        if known.1 == bundleId, known.0.age(at: now) < 150 { return known.0.value }

        let page = page()
        // Chromium's address bar does not apply them, unlike its web pages, so
        // PHTV expands the shortcut there (issue #245).
        let applies = PHTVAppDetectionService.supportsNativeSystemTextReplacements(
            bundleId, document: page.address, windowTitle: page.title)
            && !(PHTVAppDetectionService.addressBarSkipsNativeTextReplacement(bundleId) && isNamedAddressBar(bundleId: bundleId))
        answers.withLockUnchecked { $0.nativeReplacementApp = bundleId }
        return remember(applies, in: \.nativeReplacement, at: now)
    }

    /// Unlike `isAddressBar`, which guesses from the role when it cannot reach
    /// the page (a chat box deep inside counts as an address bar there), this
    /// wants the field to name itself as one.
    private static func isNamedAddressBar(bundleId: String) -> Bool {
        guard let focused = PHTVAX.focusedElement() else { return false }
        let labels = [kAXDescriptionAttribute, kAXTitleAttribute, kAXIdentifierAttribute]
        let field = PHTVAX.read(focused, labels + [kAXParentAttribute])
        guard labels.contains(where: { namesAddressBar(field[$0], bundleId: bundleId) }) else { return false }
        // A form field labelled "address" or "URL" is inside the page.
        guard let parent = field.parent else { return true }
        return !PHTVAX.firstAncestor(of: parent, depth: 40, reading: [kAXRoleAttribute]) { $0[kAXRoleAttribute] == webArea }
    }

    // MARK: - Address bars

    private static let webArea = "AXWebArea"

    /// An address bar completes what is typed with the rest of an earlier
    /// address, which the first Backspace would take instead of a letter.
    static func isAddressBar() -> Bool {
        let now = mach_absolute_time()
        let known = recall(\.addressBar)
        if known.age(at: now) < 500 { return known.value }

        // Right after a click or a change of focus a browser is often still
        // busy with its accessibility tree and misses the 50 ms. Not seeing the
        // address bar there lets its completion swallow the Backspace ("dd" is
        // "dđ"), so the first key waits a little longer.
        let isNewFocus = known.askedAt == 0
        guard let focused = PHTVAX.focusedElement() ?? (isNewFocus ? PHTVAX.focusedElement(timeout: 0.25) : nil) else {
            return remember(known.value && known.age(at: now) < 2000, in: \.addressBar, at: now)
        }

        let bundleId = frontmostBundleId
        let labels = [kAXTitleAttribute, kAXDescriptionAttribute, kAXRoleDescriptionAttribute, kAXIdentifierAttribute]
        let field = PHTVAX.read(focused, labels + [kAXRoleAttribute, kAXParentAttribute])
        let isNamed = labels.contains { namesAddressBar(field[$0], bundleId: bundleId) }
        let isInPage = !isNamed && (field[kAXRoleAttribute] == webArea || field.parent.map {
            PHTVAX.firstAncestor(of: $0, depth: 16, reading: [kAXRoleAttribute]) { $0[kAXRoleAttribute] == webArea }
        } == true)
        let isAddressBar = isAddressBar(
            role: field[kAXRoleAttribute], isNamed: isNamed, isInPage: isInPage,
            isStrict: PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId).needsStrictAddressBarDetection)

        // The browser may still name the element that had the focus before.
        if isNewFocus, !isAddressBar, answers.withLockUnchecked({ answers in
            answers.addressBarProbes -= 1
            return answers.addressBarProbes >= 0
        }) { return false }
        return remember(isAddressBar, in: \.addressBar, at: now)
    }

    /// - Parameter isStrict: a field has to name itself. In Cốc Cốc the rows of
    ///   the search history and other fields look like an address bar.
    static func isAddressBar(role: String?, isNamed: Bool, isInPage: Bool, isStrict: Bool) -> Bool {
        if isNamed { return true }
        if isInPage { return false }
        return role == "AXComboBox" || !isStrict
    }

    private static func namesAddressBar(_ label: String?, bundleId: String?) -> Bool {
        guard let label else { return false }
        let names = ["Address", "Omnibox", "Location", "URL", "Địa chỉ"]
            + (PHTVAppDetectionService.isSafariApp(bundleId) ? ["Smart Search"] : [])
        return names.contains { label.range(of: $0, options: .caseInsensitive) != nil }
    }

    // MARK: - Terminals in an editor

    /// Asked for every key in an editor, so an answer stays as long as the same
    /// element has the focus.
    static func isTerminalPanel() -> Bool {
        let now = mach_absolute_time()
        let known = recall(\.terminal)
        guard let focused = PHTVAX.focusedElement() else { return known.value && known.age(at: now) < 1000 }
        if let element = known.element, CFEqual(element, focused), known.age(at: now) < 5000 { return known.value }

        let isTerminal = PHTVAX.firstAncestor(of: focused, depth: 8, reading: names) { element in
            names.contains { PHTVAppDetectionService.namesTerminal(element[$0]) }
        // A terminal in a window of its own.
        } || windowTitle?.lowercased().hasPrefix("terminal") == true && PHTVAppDetectionService.namesTerminal(windowTitle)
        return remember(isTerminal, in: \.terminal, at: now, element: focused)
    }

    /// Claude Code redraws its prompt after every key and needs more time
    /// between them than a shell.
    static func isClaudeCodeSession() -> Bool {
        let now = mach_absolute_time()
        let known = recall(\.claudeCode)
        if known.age(at: now) < 1000 { return known.value }
        let isClaudeCode = PHTVAppDetectionService.containsClaudeCodeKeyword(windowTitle)
            || PHTVAX.focusedElement().map { focused in
                PHTVAX.firstAncestor(of: focused, depth: 8, reading: names) { element in
                    names.contains { PHTVAppDetectionService.containsClaudeCodeKeyword(element[$0]) }
                }
            } == true
        return remember(isClaudeCode, in: \.claudeCode, at: now)
    }

    private static let names = [
        kAXDescriptionAttribute, kAXRoleDescriptionAttribute, kAXHelpAttribute, kAXTitleAttribute, kAXIdentifierAttribute,
    ]

    // MARK: - Code blocks in Notion

    /// The editor of a code block drops deletions that come fast, so it gets a
    /// treatment that would spoil any other text. Never say yes elsewhere.
    static func isNotionCodeBlock() -> Bool {
        let now = mach_absolute_time()
        let bundleId = frontmostBundleId
        let isNotionApp = PHTVAppDetectionService.isNotionApp(bundleId)
        guard isNotionApp || PHTVAppDetectionService.showsWebPages(bundleId) else {
            return remember(false, in: \.notionCodeBlock, at: now)
        }
        let known = recall(\.notionCodeBlock)
        if known.age(at: now) < 120 { return known.value }

        let isNotion = isNotionApp || isNotionPage()
        let isCodeBlock = isNotion ? PHTVAX.focusedElement().map { focused in
            // In Firefox the font is often the only trace of the code block.
            !isNotionApp && isMonospacedAtCursor(focused)
                || PHTVAX.firstAncestor(of: focused, depth: 14, reading: codeBlockTraces) { element in
                    codeBlockTraces.contains { PHTVNotionCodeBlockEvidence.attributeIndicatesCodeBlock(element[$0]) }
                }
        } : nil
        return remember(
            PHTVNotionCodeBlockPolicy.resolve(
                inNotionContext: isNotion, axDetected: isCodeBlock, cachedResult: known.value,
                cacheAgeMs: known.askedAt > 0 ? known.age(at: now) : nil),
            in: \.notionCodeBlock, at: now)
    }

    private static let codeBlockTraces = [
        kAXRoleDescriptionAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXTitleAttribute, kAXIdentifierAttribute,
        "AXDOMIdentifier", kAXRoleAttribute, kAXSubroleAttribute, kAXPlaceholderValueAttribute,
    ]

    private static func isNotionPage() -> Bool {
        let page = page()
        if let address = page.address, !address.isEmpty { return PHTVNotionCodeBlockEvidence.isNotionWorkspaceURL(address) }
        if page.title?.localizedCaseInsensitiveContains("notion") == true { return true }

        // Firefox names the address on the page itself, not on its window. That
        // takes a while to find, so it holds while the title stays the same.
        let now = mach_absolute_time()
        let known = recall(\.notionPage)
        if known.page == page, known.age(at: now) < 3000 { return known.value }
        let isNotion = PHTVAX.focusedElement().map { focused in
            PHTVAX.firstAncestor(of: focused, depth: 14, reading: [kAXURLAttribute, kAXDocumentAttribute]) { element in
                PHTVNotionCodeBlockEvidence.isNotionWorkspaceURL(element[kAXURLAttribute])
                    || PHTVNotionCodeBlockEvidence.isNotionWorkspaceURL(element[kAXDocumentAttribute])
            }
        } == true
        return remember(isNotion, in: \.notionPage, at: now, page: page)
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
