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
    // MARK: - Corrections

    /// What has to be found out, and done, before letters are deleted.
    struct CorrectionPlan: Equatable {
        /// The space bar held down is the hand in Figma.
        var passesKey = false
        /// An address bar or a spreadsheet may show a suggestion.
        var asksForSuggestion = false
        /// Other apps get the same care everywhere, for want of a better way.
        var expectsSuggestion = false
        var asksForNotionCodeBlock = false
    }

    /// - Parameters:
    ///   - kind: a `HookKeyKind`.
    ///   - fixesSuggestions: the setting "Fix browsers".
    static func correctionPlan(
        for app: PHTVCompatibilityProfile, isBrowser: Bool, keyCode: UInt16, kind: Int32, deleted: Int32, added: Int32,
        fixesSuggestions: Bool
    ) -> CorrectionPlan {
        let isSpace = keyCode == KeyCode.space
        if isSpace, deleted == 0, added == 1, app.bundleId == "com.figma.Desktop" { return CorrectionPlan(passesKey: true) }
        // "/" opens a menu in many apps, and a letter that only follows the
        // others deletes nothing.
        guard deleted > 0, kind != HookKeyKind.addedLetter.rawValue, keyCode != KeyCode.slash else { return CorrectionPlan() }

        // These get their text in one piece.
        let takesWholeText = app.shouldPostToHIDTap || app.needsPrecomposedBatched
        // The program inside a virtual machine may be a browser or a
        // spreadsheet: its suggestion has to go before the first Backspace.
        let mayHideAnother = app.isNotionApp || app.isVirtualMachineApp
        return CorrectionPlan(
            asksForSuggestion: fixesSuggestions && isBrowser && !takesWholeText,
            // Some editors, Outlook first of all, need this for a space too.
            expectsSuggestion: fixesSuggestions && (!isBrowser || app.usesHybridBrowserEditorFix)
                && (!takesWholeText || mayHideAnother)
                && (!isSpace || app.needsLegacySpaceCommitFix || app.isVirtualMachineApp),
            asksForNotionCodeBlock: !takesWholeText || app.isNotionApp)
    }

    /// The address-bar check only matters where the address field completes
    /// inline. Slidepad's does not, and a wrong Accessibility answer there
    /// would put the placeholder into the page.
    static func asksForAddressBar(_ plan: CorrectionPlan, app: PHTVCompatibilityProfile) -> Bool {
        plan.asksForSuggestion && !PHTVAppDetectionService.skipsAddressBarPlaceholder(app.bundleId)
    }

    /// Makes a suggestion after the cursor go away, which would otherwise get
    /// the first Backspace instead of a letter.
    enum Preparation {
        case none
        /// The suggestion gives way to a placeholder, deleted with the rest.
        case placeholder
        /// The suggestion gives way to a selection.
        case selectingLastLetter
    }

    struct BackspacePlan: Equatable {
        var preparation = Preparation.none
        /// So many Backspaces after that.
        var count: Int32
    }

    static func backspacePlan(
        for plan: CorrectionPlan, app: PHTVCompatibilityProfile, isAddressBar: Bool, isGoogleSheets: Bool,
        isNotionCodeBlock: Bool, deleted: Int32
    ) -> BackspacePlan {
        guard deleted > 0 else { return BackspacePlan(count: 0) }
        let withPlaceholder = BackspacePlan(preparation: .placeholder, count: deleted + 1)
        // Sheets selects the rest of its suggestion, or only draws it.
        if isGoogleSheets { return withPlaceholder }
        if isCommandSurface(app, isAddressBar: isAddressBar) { return BackspacePlan(count: deleted) }
        if plan.asksForSuggestion, isAddressBar { return withPlaceholder }
        // Its editor drops keys that come close together, so the caller selects
        // the letters instead.
        if isNotionCodeBlock { return BackspacePlan(count: deleted) }
        guard plan.expectsSuggestion else { return BackspacePlan(count: deleted) }
        return app.containsUnicodeCompound
            ? BackspacePlan(preparation: .selectingLastLetter, count: deleted - 1)
            : withPlaceholder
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
    static func isCommandSurface(_ app: PHTVCompatibilityProfile, isAddressBar: Bool) -> Bool {
        isAddressBar && app.usesHybridBrowserEditorFix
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
