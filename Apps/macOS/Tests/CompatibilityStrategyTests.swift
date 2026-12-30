//
//  CompatibilityStrategyTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

final class CompatibilityStrategyTests: XCTestCase {
    private typealias Strategy = PHTVInputStrategyService

    /// What a correction needs in an app.
    private func plan(
        in bundleId: String, key: UInt16 = KEY_E, deleted: Int32 = 2, added: Int32 = 1
    ) -> (app: PHTVCompatibilityProfile, plan: Strategy.CorrectionPlan) {
        let app = PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
        return (app, Strategy.correctionPlan(
            for: app, isBrowser: app.isBrowser, keyCode: key, kind: 0, deleted: deleted, added: added, fixesSuggestions: true))
    }

    /// How the letters go away there.
    private func deletion(
        in bundleId: String, deleted: Int32 = 2, isAddressBar: Bool = false, isGoogleSheets: Bool = false,
        isNotionCodeBlock: Bool = false
    ) -> Strategy.BackspacePlan {
        let (app, plan) = plan(in: bundleId, deleted: deleted)
        return Strategy.backspacePlan(
            for: plan, app: app, isAddressBar: isAddressBar && Strategy.asksForAddressBar(plan, app: app),
            isGoogleSheets: isGoogleSheets && plan.asksForSuggestion,
            isNotionCodeBlock: isNotionCodeBlock && plan.asksForNotionCodeBlock, deleted: deleted)
    }

    func testDaVinciResolveVariantsPreferLowLatencyEventContext() {
        for bundleId in [
            "com.blackmagic-design.DaVinciResolve",
            "com.blackmagic-design.DaVinciResolveStudio",
            "com.blackmagic-design.DaVinciResolveLite",
            "com.blackmagic-design.DaVinciResolveAppStore"
        ] {
            XCTAssertTrue(
                PHTVAppDetectionService.prefersLowLatencyEventContext(bundleId),
                bundleId
            )
        }

        XCTAssertFalse(
            PHTVAppDetectionService.prefersLowLatencyEventContext("com.apple.TextEdit")
        )
    }

    func testPhotoshopUsesLowLatencyContext() {
        for bundleId in ["com.adobe.Photoshop", "com.adobe.PhotoshopBeta", "COM.ADOBE.PHOTOSHOP"] {
            XCTAssertTrue(PHTVAppDetectionService.prefersLowLatencyEventContext(bundleId), bundleId)
        }
        for bundleId in ["com.adobe.Reader", "com.apple.TextEdit", "com.google.Chrome"] {
            XCTAssertFalse(PHTVAppDetectionService.prefersLowLatencyEventContext(bundleId), bundleId)
        }
    }

    func testOutlookNeedsLegacySpaceCommitFix() {
        XCTAssertTrue(PHTVAppDetectionService.needsLegacySpaceCommitFix("com.microsoft.Outlook"))
        XCTAssertTrue(PHTVAppDetectionService.needsLegacySpaceCommitFix("com.microsoft.outlook"))
        XCTAssertFalse(PHTVAppDetectionService.needsLegacySpaceCommitFix("com.apple.TextEdit"))
    }

    func testOnlyOutlookNeedsThePlaceholderForASpace() {
        XCTAssertTrue(plan(in: "com.microsoft.Outlook", key: KEY_SPACE, deleted: 4).plan.expectsSuggestion)
        XCTAssertFalse(plan(in: "com.apple.TextEdit", key: KEY_SPACE, deleted: 4).plan.expectsSuggestion)
        XCTAssertTrue(plan(in: "com.apple.TextEdit", deleted: 4).plan.expectsSuggestion)
    }

    func testASlashAndTheHandOfFigmaAreLeftAlone() {
        XCTAssertEqual(plan(in: "com.apple.TextEdit", key: KEY_SLASH).plan, Strategy.CorrectionPlan())
        XCTAssertTrue(plan(in: "com.figma.Desktop", key: KEY_SPACE, deleted: 0).plan.passesKey)
        XCTAssertFalse(plan(in: "com.figma.Desktop", key: KEY_SPACE, deleted: 3).plan.passesKey)
    }

    /// The window of Winport's machines, whichever of its programs shows it.
    func testVirtualMachinesAreToldApart() {
        for bundleId in ["com.phamhungtien.Winport", "com.phamhungtien.Winport.engine", "com.phamhungtien.winport.engine"] {
            XCTAssertTrue(PHTVAppDetectionService.isVirtualMachineApp(bundleId), bundleId)
            XCTAssertTrue(PHTVAppDetectionService.prefersLowLatencyEventContext(bundleId), bundleId)
            XCTAssertTrue(PHTVAppDetectionService.needsPrecomposedBatched(bundleId), bundleId)
            XCTAssertFalse(PHTVAppDetectionService.supportsNativeSystemTextReplacements(bundleId), bundleId)
            XCTAssertFalse(PHTVAppDetectionService.isBrowserApp(bundleId), bundleId)
        }
        for bundleId in ["com.phamhungtien.phtv", "com.phamhungtien.LunarV", "com.phamhungtien.WinportX", nil] {
            XCTAssertFalse(PHTVAppDetectionService.isVirtualMachineApp(bundleId), bundleId ?? "nil")
        }
        XCTAssertTrue(plan(in: "com.phamhungtien.Winport.engine", key: KEY_SPACE, deleted: 4).plan.expectsSuggestion)
        XCTAssertFalse(plan(in: "com.phamhungtien.Winport.engine").plan.asksForNotionCodeBlock)
    }

    func testCocCocAndEdgeNeedStrictAddressBarDetection() {
        XCTAssertTrue(PHTVAppDetectionService.needsStrictAddressBarDetection("com.coccoc.browser"))
        XCTAssertTrue(PHTVAppDetectionService.needsStrictAddressBarDetection("com.microsoft.edgemac"))
        XCTAssertTrue(PHTVAppDetectionService.needsStrictAddressBarDetection("com.microsoft.Edge"))
        XCTAssertFalse(PHTVAppDetectionService.needsStrictAddressBarDetection("com.google.Chrome"))
    }

    func testZaloContextDetectionCoversDesktopAndWebWithoutFalseAppMatches() {
        XCTAssertTrue(PHTVAppDetectionService.isZaloApp("com.vng.Zalo"))
        XCTAssertTrue(PHTVAppDetectionService.isZaloContext(
            bundleId: "com.google.Chrome",
            document: "https://chat.zalo.me/",
            windowTitle: nil
        ))
        XCTAssertTrue(PHTVAppDetectionService.isZaloContext(
            bundleId: "com.apple.Safari",
            document: nil,
            windowTitle: "Zalo Web"
        ))
        XCTAssertFalse(PHTVAppDetectionService.isZaloContext(
            bundleId: "com.google.Chrome",
            document: "https://example.com/",
            windowTitle: "Example"
        ))
        XCTAssertFalse(PHTVAppDetectionService.isZaloContext(
            bundleId: "com.apple.TextEdit",
            document: nil,
            windowTitle: "Zalo"
        ))
    }

    func testGoogleSheetsContextDetectionRequiresBrowserAndSheetsPage() {
        XCTAssertTrue(PHTVAppDetectionService.isGoogleSheetsContext(
            bundleId: "com.google.Chrome",
            document: "https://docs.google.com/spreadsheets/d/abc/edit",
            windowTitle: nil
        ))
        XCTAssertTrue(PHTVAppDetectionService.isGoogleSheetsContext(
            bundleId: "com.apple.Safari",
            document: nil,
            windowTitle: "Bảng theo dõi - Google Trang tính"
        ))
        XCTAssertFalse(PHTVAppDetectionService.isGoogleSheetsContext(
            bundleId: "com.google.Chrome",
            document: "https://docs.google.com/document/d/abc/edit",
            windowTitle: "Tài liệu - Google Docs"
        ))
        XCTAssertFalse(PHTVAppDetectionService.isGoogleSheetsContext(
            bundleId: "com.apple.TextEdit",
            document: "https://docs.google.com/spreadsheets/d/abc/edit",
            windowTitle: "Google Sheets"
        ))
    }

    func testOnlyLongShortcutsInZaloArePasted() {
        let length = Strategy.pastedTextLength
        XCTAssertTrue(Strategy.pastesShortcut(length: length, isZalo: true, codeTable: 0))
        XCTAssertFalse(Strategy.pastesShortcut(length: length - 1, isZalo: true, codeTable: 0))
        XCTAssertFalse(Strategy.pastesShortcut(length: length, isZalo: false, codeTable: 0))
        XCTAssertFalse(Strategy.pastesShortcut(length: length, isZalo: true, codeTable: 2))
    }

    func testAtlasIsCorrectedLikeOtherBrowsers() {
        let (app, plan) = plan(in: "com.openai.atlas")
        XCTAssertTrue(app.containsUnicodeCompound)
        XCTAssertTrue(plan.asksForSuggestion)
        XCTAssertFalse(plan.expectsSuggestion)
    }

    /// Slidepad shows web pages in WebKit, and its web editors (Instagram's
    /// message box) throw away a correction that starts with the placeholder.
    /// Its address field has no inline completion, so Slidepad never needs the
    /// placeholder: not for pages, and not when Accessibility reports a focus
    /// outside the page. Setapp's edition has a name of its own.
    func testSlidepadNeverGetsThePlaceholder() {
        for slidepad in ["com.slidepad.slidepad", "com.slidepad.slidepad-setapp"] {
            let (app, plan) = plan(in: slidepad)
            XCTAssertFalse(plan.expectsSuggestion, slidepad)
            XCTAssertFalse(Strategy.asksForAddressBar(plan, app: app), slidepad)
            XCTAssertEqual(deletion(in: slidepad, isAddressBar: true), .init(count: 2), slidepad)
        }
        let (chrome, plan) = plan(in: "com.google.Chrome")
        XCTAssertTrue(Strategy.asksForAddressBar(plan, app: chrome))
        XCTAssertEqual(deletion(in: "com.google.Chrome", isAddressBar: true), .init(preparation: .placeholder, count: 3))
        XCTAssertEqual(deletion(in: "com.google.Chrome"), .init(count: 2))
    }

    /// The key event can name the app under Slidepad's panel; the focused
    /// element still says Slidepad, and that wins.
    func testOverlayPanelWinsOverTheAppUnderneath() {
        let slidepad = "com.slidepad.slidepad"
        XCTAssertTrue(PHTVAppDetectionService.isOverlayPanelApp(slidepad))
        XCTAssertFalse(PHTVAppDetectionService.isOverlayPanelApp("com.apple.finder"))
        XCTAssertEqual(PHTVAppContextService.effectiveBundleId(
            eventTarget: "com.apple.finder", focused: slidepad, spotlightActive: false), slidepad)
        XCTAssertEqual(PHTVAppContextService.effectiveBundleId(
            eventTarget: slidepad, focused: "com.apple.finder", spotlightActive: false), slidepad)
        // Ordinary apps keep the event target, with the focused app as fallback.
        XCTAssertEqual(PHTVAppContextService.effectiveBundleId(
            eventTarget: "com.apple.TextEdit", focused: "com.apple.Notes", spotlightActive: false), "com.apple.TextEdit")
        XCTAssertEqual(PHTVAppContextService.effectiveBundleId(
            eventTarget: nil, focused: "com.apple.Notes", spotlightActive: false), "com.apple.Notes")
        XCTAssertEqual(PHTVAppContextService.effectiveBundleId(
            eventTarget: "com.apple.TextEdit", focused: "com.apple.Spotlight", spotlightActive: true), "com.apple.Spotlight")
    }

    /// A Slidepad user's bug report named com.slidepad.slidepad-setapp: Setapp
    /// editions carry Setapp's "-setapp" suffix and must get the same
    /// handling as the direct download (3.7.15 gave them the placeholder).
    func testSlidepadWaitsAfterEachBackspace() {
        let suiteName = "PHTVPacedReplacementTests"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let key = PHTVAppDetectionService.pacedReplacementDelayDefaultsKey
        let standard = PHTVAppDetectionService.defaultPacedReplacementDelayMs
        for slidepad in ["com.slidepad.slidepad", "com.slidepad.slidepad-setapp"] {
            XCTAssertEqual(PHTVAppDetectionService.pacedReplacementDelayMs(slidepad, defaults: defaults), standard)
        }
        for other in ["com.apple.Safari", "com.google.Chrome", "com.tinyspeck.slackmacgap", "com.apple.TextEdit", nil] {
            XCTAssertEqual(PHTVAppDetectionService.pacedReplacementDelayMs(other, defaults: defaults), 0)
        }

        defaults.set(90, forKey: key)
        XCTAssertEqual(PHTVAppDetectionService.pacedReplacementDelayMs("com.slidepad.slidepad-setapp", defaults: defaults), 90)
        XCTAssertEqual(PHTVAppDetectionService.pacedReplacementDelayMs("com.apple.Safari", defaults: defaults), 0)
        defaults.set(0, forKey: key)
        XCTAssertEqual(PHTVAppDetectionService.pacedReplacementDelayMs("com.slidepad.slidepad", defaults: defaults), 0)
        defaults.set(10_000, forKey: key)
        XCTAssertEqual(PHTVAppDetectionService.pacedReplacementDelayMs("com.slidepad.slidepad", defaults: defaults),
                       PHTVAppDetectionService.maxPacedReplacementDelayMs)
        defaults.set(-5, forKey: key)
        XCTAssertEqual(PHTVAppDetectionService.pacedReplacementDelayMs("com.slidepad.slidepad", defaults: defaults), 0)
    }

    func testSetappEditionsMatchTheirDirectDownload() {
        let setapp = "com.slidepad.slidepad-setapp"
        XCTAssertEqual(PHTVBundleIdMatching.canonical(setapp), "com.slidepad.slidepad")
        XCTAssertEqual(PHTVBundleIdMatching.canonical(" Com.Slidepad.Slidepad-Setapp "), "com.slidepad.slidepad")
        XCTAssertEqual(PHTVBundleIdMatching.canonical("-setapp"), "-setapp")
        XCTAssertNil(PHTVBundleIdMatching.canonical("  "))

        XCTAssertTrue(PHTVAppDetectionService.isBrowserApp(setapp))
        XCTAssertTrue(PHTVAppDetectionService.isOverlayPanelApp(setapp))
        XCTAssertTrue(PHTVAppDetectionService.skipsAddressBarPlaceholder(setapp))
        XCTAssertTrue(PHTVAppDetectionService.containsUnicodeCompound(setapp))
        XCTAssertEqual(PHTVCompatibilityProfileResolver.resolve(forBundleId: setapp).kind, .browser)
        XCTAssertTrue(PHTVAppDetectionService.bundleId(setapp, matchesAppListBundleId: "com.slidepad.slidepad"))

        // Other Setapp apps resolve like their direct editions too.
        XCTAssertEqual(PHTVCompatibilityProfileResolver.resolve(forBundleId: "com.tinyspeck.slackmacgap-setapp").kind,
                       PHTVCompatibilityProfileResolver.resolve(forBundleId: "com.tinyspeck.slackmacgap").kind)
    }

    /// Quest, the prompt of Qoder, looks like an address bar, but the placeholder
    /// would take part of the next word there. The editor is another matter.
    func testQoderQuestGetsSlowerKeysInsteadOfThePlaceholder() {
        let qoder = PHTVCompatibilityProfileResolver.resolve(forBundleId: "com.qoder.ide")
        XCTAssertTrue(qoder.isIDEApp)
        XCTAssertTrue(qoder.usesHybridBrowserEditorFix)
        XCTAssertTrue(Strategy.isCommandSurface(qoder, isAddressBar: true))
        XCTAssertFalse(Strategy.isCommandSurface(qoder, isAddressBar: false))
        let chrome = PHTVCompatibilityProfileResolver.resolve(forBundleId: "com.google.Chrome")
        XCTAssertFalse(Strategy.isCommandSurface(chrome, isAddressBar: true))

        XCTAssertEqual(deletion(in: "com.qoder.ide", isAddressBar: true), .init(count: 2))
        XCTAssertEqual(deletion(in: "com.qoder.ide"), .init(preparation: .selectingLastLetter, count: 1))
    }

    func testAFileCalledTerminalIsNoTerminal() {
        for name in ["Terminal 1, zsh", "Terminal input", "Terminal tool window", "xterm-helper", "workbench.panel.terminal.integrated", "TERMINAL"] {
            XCTAssertTrue(PHTVAppDetectionService.namesTerminal(name), name)
        }
        for name in ["terminal.ts, Editor Group 1", "Terminal.kt", "empty.swift", "pretty", "shell.nix", "console", "nonterminal", "", nil] {
            XCTAssertFalse(PHTVAppDetectionService.namesTerminal(name), name ?? "nil")
        }
    }

    func testDesktopAppsMadeWithBrowsersShowNoWebPages() {
        for app in ["com.google.Chrome", "org.mozilla.firefox", "com.apple.Safari"] {
            XCTAssertTrue(PHTVAppDetectionService.showsWebPages(app), app)
        }
        for app in ["com.tinyspeck.slackmacgap", "com.hnc.Discord", "md.obsidian", "com.apple.TextEdit"] {
            XCTAssertFalse(PHTVAppDetectionService.showsWebPages(app), app)
        }
    }

    // MARK: - Address bars

    /// Cốc Cốc and Edge: rows of the search history (AXRow, AXList…) are no
    /// address bars, and neither is a field that does not say so.
    func testStrictBrowsersWantAFieldToNameItself() {
        for role in ["AXTextField", "AXRow", "AXList", "AXOutline", "AXGroup", "AXStaticText", "AXMenuItem", nil] {
            XCTAssertFalse(PHTVFocusedPlace.isAddressBar(role: role, isNamed: false, isInPage: false, isStrict: true), role ?? "nil")
            XCTAssertTrue(PHTVFocusedPlace.isAddressBar(role: role, isNamed: true, isInPage: false, isStrict: true), role ?? "nil")
            XCTAssertTrue(PHTVFocusedPlace.isAddressBar(role: role, isNamed: false, isInPage: false, isStrict: false), role ?? "nil")
            XCTAssertFalse(PHTVFocusedPlace.isAddressBar(role: role, isNamed: false, isInPage: true, isStrict: false), role ?? "nil")
        }
        XCTAssertTrue(PHTVFocusedPlace.isAddressBar(role: "AXComboBox", isNamed: false, isInPage: false, isStrict: true))
    }

    // MARK: - Deleting

    func testLettersGoAwayAsTheAppNeedsIt() {
        // One Backspace takes a letter and its accent there, so the first one
        // goes to a selection.
        XCTAssertEqual(deletion(in: "com.qoder.ide", deleted: 4), .init(preparation: .selectingLastLetter, count: 3))
        XCTAssertEqual(deletion(in: "com.apple.TextEdit", deleted: 4), .init(preparation: .placeholder, count: 5))
        XCTAssertEqual(deletion(in: "com.google.Chrome", deleted: 1, isGoogleSheets: true), .init(preparation: .placeholder, count: 2))
        XCTAssertEqual(deletion(in: "net.whatsapp.WhatsApp", deleted: 4), .init(count: 4))
        XCTAssertEqual(deletion(in: "com.apple.TextEdit", deleted: 0), .init(count: 0))
    }

    /// Notion gets its text in one piece, but has to be asked for a code block
    /// all the same. There the caller deletes in a way of its own.
    func testNotionIsAskedForCodeBlocks() {
        XCTAssertTrue(plan(in: "notion.id").plan.asksForNotionCodeBlock)
        XCTAssertTrue(plan(in: "notion.id").plan.expectsSuggestion)
        XCTAssertFalse(plan(in: "net.whatsapp.WhatsApp").plan.asksForNotionCodeBlock)
        XCTAssertEqual(deletion(in: "notion.id", deleted: 4, isNotionCodeBlock: true), .init(count: 4))
    }

    // MARK: - Writing

    func testWhereLettersGoOneByOne() {
        func sends(_ bundleId: String, isRestore: Bool = false, isSetting: Bool = false) -> Bool {
            Strategy.sendsLetterByLetter(
                app: PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId), isRestore: isRestore, isSetting: isSetting)
        }
        XCTAssertFalse(sends("com.apple.TextEdit"))
        XCTAssertTrue(sends("com.apple.TextEdit", isSetting: true))
        XCTAssertTrue(sends("com.apple.Safari"))
        XCTAssertFalse(sends("com.apple.Safari", isRestore: true), "the keys could be composed again")
        for whole in ["notion.id", "net.whatsapp.WhatsApp", "com.apple.Terminal", "com.apple.Spotlight"] {
            XCTAssertFalse(sends(whole, isSetting: true), whole)
        }
        func sendsShortcut(_ bundleId: String) -> Bool {
            Strategy.sendsShortcutLetterByLetter(app: PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId), isSetting: false)
        }
        XCTAssertFalse(sendsShortcut("notion.id"))
        XCTAssertTrue(sendsShortcut("com.apple.Terminal"))
    }
}
