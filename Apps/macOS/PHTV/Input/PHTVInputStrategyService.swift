//
//  PHTVInputStrategyService.swift
//  PHTV
//
//  How a correction reaches the app at hand. Only decisions, from what is known
//  about the app and the place in it, so that tests can go through all of them.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

enum PHTVInputStrategyService {
    // MARK: - Deleting letters

    /// Makes a suggestion after the cursor go away, which would otherwise get
    /// the first Backspace instead of a letter.
    enum Preparation {
        case none
        /// The suggestion gives way to a placeholder, deleted with the rest.
        case placeholder
        /// The suggestion gives way to a selection.
        case selectingLastLetter
    }

    /// Editors that lose keys which come as fast as a program sends them.
    enum Editor {
        case ordinary
        case notionCodeBlock
        /// Quest, the prompt of Qoder.
        case commandSurface
    }

    struct Deletion: Equatable {
        var preparation = Preparation.none
        /// So many Backspaces after that.
        var count: Int32
        var editor = Editor.ordinary
    }

    /// How letters before the cursor go away.
    ///
    /// A placeholder is one more letter to draw and to delete each time. In an
    /// app that draws slowly the text then jumps back and forth, at the end of a
    /// line even to the next line, and editors made for the web can throw the
    /// whole correction away. So only where something may be suggested.
    /// - Parameters:
    ///   - kind: a `HookKeyKind`.
    ///   - expectsSuggestions: the setting "Fix browsers".
    static func deletion(
        of count: Int32, in app: PHTVCompatibilityProfile, isBrowser: Bool, at place: PHTVPlace, keyCode: UInt16, kind: Int32,
        expectsSuggestions: Bool
    ) -> Deletion {
        guard count > 0 else { return Deletion(count: 0) }
        let plain = Deletion(count: count)
        // "/" opens a menu in many apps, and a letter that only follows the
        // others deletes nothing.
        guard kind != HookKeyKind.addedLetter.rawValue, keyCode != KeyCode.slash else { return plain }

        // These get their text in one piece.
        let takesWholeText = app.shouldPostToHIDTap || app.needsPrecomposedBatched
        let withPlaceholder = Deletion(preparation: .placeholder, count: count + 1)
        if expectsSuggestions, isBrowser, !takesWholeText {
            // Sheets selects the rest of its suggestion, or only draws it.
            if place.isGoogleSheets { return withPlaceholder }
            if isCommandSurface(app, at: place) { return Deletion(count: count, editor: .commandSurface) }
            if place.isAddressBar, PHTVAppDetectionService.completesAddresses(app.bundleId) { return withPlaceholder }
        }
        if place.isNotionCodeBlock, !takesWholeText || app.isNotionApp { return Deletion(count: count, editor: .notionCodeBlock) }
        guard expectsSuggestions, mayShowSuggestion(app, isBrowser: isBrowser, at: place, keyCode: keyCode, takesWholeText: takesWholeText)
        else { return plain }
        return app.containsUnicodeCompound ? Deletion(preparation: .selectingLastLetter, count: count - 1) : withPlaceholder
    }

    private static func mayShowSuggestion(
        _ app: PHTVCompatibilityProfile, isBrowser: Bool, at place: PHTVPlace, keyCode: UInt16, takesWholeText: Bool
    ) -> Bool {
        // The program inside a virtual machine may be a browser or a
        // spreadsheet: its suggestion has to go before the first Backspace.
        let mayHideAnother = app.isNotionApp || app.isVirtualMachineApp
        if takesWholeText, !mayHideAnother { return false }
        if isBrowser, !app.usesHybridBrowserEditorFix { return false }
        // Some editors, Outlook first of all, need this for a space too.
        if keyCode == KeyCode.space, !app.needsLegacySpaceCommitFix, !app.isVirtualMachineApp { return false }
        // A terminal shows its suggestions on its own, beside what is typed.
        if app.showsNoSuggestions || app.isCliTarget { return false }
        return !place.isPlainText || app.completesInTexts || mayHideAnother || isBrowser
    }

    /// The space bar held down is the hand in Figma.
    static func passesKey(_ keyCode: UInt16, deleting count: Int32, adding added: Int32, in app: PHTVCompatibilityProfile) -> Bool {
        keyCode == KeyCode.space && count == 0 && added == 1 && app.bundleId == "com.figma.Desktop"
    }

    /// Whether letters go one by one, as keys.
    static func sendsLetterByLetter(app: PHTVCompatibilityProfile, isRestore: Bool, isSetting: Bool) -> Bool {
        // The keys of a restored word could be composed again.
        !app.shouldPostToHIDTap && !app.isCliTarget && !app.needsPrecomposedBatched && !isRestore
            && (isSetting || app.needsStepByStep)
    }

    // MARK: - Qoder

    /// Qoder's Quest prompt looks like an address bar to Accessibility but is a
    /// Chromium editor. The placeholder there takes part of the next word away,
    /// so it gets slower keys instead.
    static func isCommandSurface(_ app: PHTVCompatibilityProfile, at place: PHTVPlace) -> Bool {
        place.isAddressBar && app.usesHybridBrowserEditorFix
    }

    /// One frame of its renderer and a little more: the next key could otherwise
    /// arrive before the correction.
    static let commandSurfaceSettleUs: UInt64 = 20_000

    // MARK: - Shortcuts

    static func sendsShortcutLetterByLetter(app: PHTVCompatibilityProfile, isSetting: Bool) -> Bool {
        app.isCliTarget || !app.needsPrecomposedBatched && (isSetting || app.needsStepByStep)
    }

    /// Zalo loses parts of a long text that is typed, so it is pasted.
    static let pastedTextLength = 128

    static func pastesShortcut(length: Int, isZalo: Bool, codeTable: Int32) -> Bool {
        isZalo && codeTable == Int32(CodeTable.unicode.toIndex()) && length >= pastedTextLength
    }

    // MARK: - Code tables

    /// Search fields get their text through Accessibility, which knows nothing
    /// of accents that follow their letter.
    static func usesUnicode(insteadOf codeTable: Int32, in app: PHTVCompatibilityProfile) -> Bool {
        codeTable == Int32(CodeTable.unicodeComposite.toIndex()) && app.isSpotlightLike
    }
}
