//
//  PHTVFocusedText.swift
//  PHTV
//
//  Reads and changes the text at the cursor through Accessibility, for fields
//  that drop the keys a program sends.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import ApplicationServices
import Foundation

enum PHTVFocusedText {
    // MARK: - Replacing letters

    /// Takes letters away before the cursor and puts a text in their place.
    /// False when the field did not take it, so keys have to do it.
    static func replace(deleting count: Int, with text: String) -> Bool {
        guard let field = fieldWithKeys() else { return false }

        // The letters typed a moment ago reach the field on their own way.
        // Editing before they are there would take away the wrong ones.
        var settled: AXTextReplacementPlan?
        for attempt in 0..<4 {
            guard let plan = plan(in: field, deleting: count, insertion: text) else { return false }
            settled = plan
            if count == 0 || plan.looksSettled(insertion: text) { break }
            if attempt < 3 { usleep(3000) }
        }
        guard let plan = settled,
              AXUIElementSetAttributeValue(field, kAXValueAttribute as CFString, plan.value as CFString) == .success else { return false }
        _ = PHTVAX.set(field, kAXSelectedTextRangeAttribute, to: CFRange(location: plan.caret, length: 0))
        return count == 0 || shows(plan, in: field)
    }

    /// Some apps say yes and leave everything as it was, or need a moment.
    private static func shows(_ plan: AXTextReplacementPlan, in field: AXUIElement) -> Bool {
        for attempt in 0..<2 {
            if let value = PHTVAX.value(field, kAXValueAttribute) {
                let text = value as? String ?? ""
                if isSameText(text, plan.value) || plan.includesTrailingSelection && beginsWith(text, plan.value) { return true }
            }
            if attempt == 0 { usleep(2000) }
        }
        return false
    }

    private static func plan(in field: AXUIElement, deleting count: Int, insertion: String) -> AXTextReplacementPlan? {
        // Without the selection the end of the text would only be a guess. The
        // keys then work at the real cursor.
        guard let value = PHTVAX.string(field, kAXValueAttribute),
              let selection = PHTVAX.range(field, kAXSelectedTextRangeAttribute) else { return nil }
        return AXTextReplacementPlan.make(
            value: value, selection: NSRange(location: selection.location, length: selection.length),
            backspaceCount: count, insertion: insertion)
    }

    /// The focused field of the app that gets the keys. A floating panel can
    /// have them while another app stays in front, and then the system-wide
    /// answer may name a field of that app.
    private static func fieldWithKeys() -> AXUIElement? {
        let focused = PHTVAX.focusedElement()
        let target = PHTVEventCallbackService.keyTargetPID
        guard let bundleId = PHTVKeyEventSenderService.target.app.bundleId, PHTVAXQueryGate.canQuery(pid: target) else { return focused }
        func isTarget(_ pid: pid_t) -> Bool { PHTVAppContextService.bundleId(fromPID: pid, skipAccessibility: true) == bundleId }

        if let focused {
            let owner = PHTVAX.pid(of: focused)
            if owner == target || isTarget(owner) { return focused }
        }
        guard isTarget(target) else { return focused }
        return PHTVAX.element(AXUIElementCreateApplication(target), kAXFocusedUIElementAttribute) ?? focused
    }

    /// Accents can be part of a letter or follow it.
    static func isSameText(_ one: String, _ other: String) -> Bool {
        one == other || one.precomposedStringWithCanonicalMapping.utf16.elementsEqual(other.precomposedStringWithCanonicalMapping.utf16)
    }

    private static func beginsWith(_ text: String, _ beginning: String) -> Bool {
        text.hasPrefix(beginning)
            || text.precomposedStringWithCanonicalMapping.hasPrefix(beginning.precomposedStringWithCanonicalMapping)
    }

    /// Where the letters begin that so many Backspaces take away. The engine
    /// counts letters. Counting UTF-16 units instead could end between a letter
    /// and its accent, or inside an emoji.
    static func deletionStart(in text: String, caret: Int, count: Int) -> Int {
        let text = text as NSString
        var start = max(0, min(caret, text.length)), left = count
        while start > 0, left > 0 {
            start = text.rangeOfComposedCharacterSequence(at: start - 1).location
            left -= 1
        }
        return start
    }

    // MARK: - Selecting letters

    /// Selects letters before the cursor, so that the text typed next takes
    /// their place. Chromium's code editors take a selection from Accessibility
    /// but no text, and drop Backspaces that come fast. True only when the
    /// selection is really there.
    static func selectBackward(_ count: Int) -> Bool {
        guard count > 0, let field = PHTVAX.focusedElement() else { return false }

        // While the user types fast, the last change may still be on its way.
        // The cursor has settled when it is at the same place twice.
        var cursor: Int?
        var before = -1
        for _ in 0..<5 {
            guard let selection = PHTVAX.range(field, kAXSelectedTextRangeAttribute) else { return false }
            if selection.length == 0, selection.location == before {
                cursor = before
                break
            }
            before = selection.length == 0 ? selection.location : -1
            usleep(8000)
        }
        guard let cursor, cursor >= count else { return false }

        let letters = CFRange(location: cursor - count, length: count)
        guard PHTVAX.set(field, kAXSelectedTextRangeAttribute, to: letters) else { return false }
        for _ in 0..<4 {
            usleep(12_000)
            guard let selection = PHTVAX.range(field, kAXSelectedTextRangeAttribute) else { break }
            if selection.location == letters.location, selection.length == letters.length { return true }
        }

        // It could still come late, and Backspaces would then delete twice.
        if PHTVAX.set(field, kAXSelectedTextRangeAttribute, to: CFRange(location: cursor, length: 0)) { usleep(8000) }
        return false
    }

    // MARK: - Where a sentence begins

    /// Whether the cursor is where a sentence begins.
    static func beginsSentence() -> Bool {
        guard let field = PHTVAX.focusedElement() else { return false }
        let cursor = PHTVAX.range(field, kAXSelectedTextRangeAttribute)?.location
        // The last words before the cursor say enough, and the whole text of a
        // field can be a book.
        if let cursor, cursor > 0 {
            var words = CFRange(location: max(0, cursor - 100), length: min(cursor, 100))
            var copy: CFTypeRef?
            if let range = AXValueCreate(.cfRange, &words),
               AXUIElementCopyParameterizedAttributeValue(
                   field, kAXStringForRangeParameterizedAttribute as CFString, range, &copy) == .success,
               let text = copy as? String, !text.isEmpty {
                return beginsSentence(after: text)
            }
        }
        guard let value = PHTVAX.value(field, kAXValueAttribute) else { return false }
        let text = (value as? String ?? "") as NSString
        return beginsSentence(after: text.substring(to: max(0, min(cursor ?? text.length, text.length))))
    }

    private static let abbreviations: Set<String> = [
        "mr", "mrs", "ms", "dr", "prof", "sr", "jr", "st", "vs", "etc", "eg", "ie",
        "tp", "q", "p", "ths", "ts", "gs", "pgs",
    ]

    /// Whether the text ends where a sentence ends. "TP.", "A." and "3." do not.
    static func beginsSentence(after text: String) -> Bool {
        let closing = Set<Character>("\"')]}”’»")
        let rest = text[...].trimmingSuffix { $0.isWhitespace || closing.contains($0) }
        guard let end = rest.last else { return true }
        guard ".!?".contains(end) else { return false }
        guard end == "." else { return true }
        let word = rest.dropLast().trimmingSuffix(while: \.isWhitespace).reversed().prefix { $0.isLetter || $0.isNumber }
        let name = String(word.reversed()).lowercased()
        // "Dạ vâng ạ." is a sentence.
        let isInitial = name.count == 1 && name.first!.isASCII
        return !name.isEmpty && !isInitial && !name.allSatisfy(\.isNumber) && !abbreviations.contains(name)
    }
}

private extension Substring {
    func trimmingSuffix(while isPart: (Character) -> Bool) -> Substring {
        self[..<(lastIndex { !isPart($0) }.map(index(after:)) ?? startIndex)]
    }
}
