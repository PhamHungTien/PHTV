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

    private func profile(_ bundleId: String) -> PHTVCompatibilityProfile {
        PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
    }

    /// How letters go away in an app.
    private func deletion(
        in bundleId: String, _ count: Int32 = 2, key: UInt16 = KEY_E, kind: HookKeyKind = .none, at place: PHTVPlace = PHTVPlace()
    ) -> Strategy.Deletion {
        let app = profile(bundleId)
        return Strategy.deletion(
            of: count, in: app, isBrowser: app.isBrowser, at: place, keyCode: key, kind: kind.rawValue, expectsSuggestions: true)
    }

    private let addressBar = PHTVPlace(isAddressBar: true)
    private let text = PHTVPlace(isPlainText: true)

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
        XCTAssertEqual(deletion(in: "com.microsoft.Outlook", 4, key: KEY_SPACE), .init(preparation: .placeholder, count: 5))
        XCTAssertEqual(deletion(in: "com.microsoft.Outlook", 4, key: KEY_SPACE, at: text), .init(preparation: .placeholder, count: 5))
        XCTAssertEqual(deletion(in: "com.apple.TextEdit", 4, key: KEY_SPACE), .init(count: 4))
        XCTAssertEqual(deletion(in: "com.apple.TextEdit", 4), .init(preparation: .placeholder, count: 5))
    }

    func testASlashAndTheHandOfFigmaAreLeftAlone() {
        XCTAssertEqual(deletion(in: "com.apple.TextEdit", key: KEY_SLASH), .init(count: 2))
        XCTAssertEqual(deletion(in: "com.apple.TextEdit", kind: .addedLetter), .init(count: 2))
        XCTAssertTrue(Strategy.passesKey(KEY_SPACE, deleting: 0, adding: 1, in: profile("com.figma.Desktop")))
        XCTAssertFalse(Strategy.passesKey(KEY_SPACE, deleting: 3, adding: 1, in: profile("com.figma.Desktop")))
        XCTAssertFalse(Strategy.passesKey(KEY_SPACE, deleting: 0, adding: 1, in: profile("com.apple.TextEdit")))
    }

    // MARK: - The placeholder

    /// It is one more letter to draw and to delete with every accent. Where the
    /// app draws slowly the text jumps back and forth, at the end of a line even
    /// to the next one.
    func testATextOfSeveralLinesGetsNoPlaceholder() {
        for app in [
            "com.apple.TextEdit", "com.apple.Notes", "ru.keepcoder.Telegram", "com.tdesktop.Telegram", "com.apple.mail",
            "com.apple.iWork.Pages", "com.microsoft.Word", "com.jetbrains.intellij", "com.apple.dt.Xcode", "com.sublimetext.3",
        ] {
            XCTAssertEqual(deletion(in: app, 3, at: text), .init(count: 3), app)
            XCTAssertNotEqual(deletion(in: app, 3).preparation, .none, "\(app): a field of one line may complete")
        }
    }

    /// What is built like a browser shows its suggestions beside the text, and
    /// its editors may throw a correction away that begins with a placeholder.
    func testAppsBuiltLikeABrowserGetNoPlaceholder() {
        for app in ["com.vng.zalo", "com.facebook.archon.developerID", "com.anthropic.claudefordesktop", "com.microsoft.VSCode",
                    "com.todesktop.230313mzl4w4u92", "com.microsoft.teams2", "com.tinyspeck.slackmacgap", "com.hnc.Discord", "md.obsidian"] {
            XCTAssertEqual(deletion(in: app, 3), .init(count: 3), app)
            XCTAssertEqual(deletion(in: app, 3, at: addressBar), .init(count: 3), "\(app) has no address bar")
        }
        XCTAssertEqual(deletion(in: Bundle.main.bundleIdentifier!, 3), .init(count: 3), "PHTV's own fields")
        XCTAssertEqual(deletion(in: "com.adobe.Photoshop", 3), .init(count: 3))
    }

    /// A cell is a text of several lines to Accessibility, and completes itself.
    func testSpreadsheetsKeepThePlaceholder() {
        for app in ["com.microsoft.Excel", "com.microsoft.Outlook", "com.apple.iWork.Numbers", "org.libreoffice.script", "com.kingsoft.wpsoffice.mac.global"] {
            XCTAssertEqual(deletion(in: app, 3, at: text), .init(preparation: .placeholder, count: 4), app)
        }
        XCTAssertEqual(deletion(in: "com.google.Chrome", 1, at: PHTVPlace(isGoogleSheets: true)), .init(preparation: .placeholder, count: 2))
    }

    func testTerminalsGetNoPlaceholder() {
        XCTAssertEqual(deletion(in: "com.apple.Terminal", 3), .init(count: 3))
        let panel = PHTVCompatibilityProfileResolver.resolve(
            forBundleId: "com.jetbrains.intellij", spotlightActive: false, isTerminalPanel: true, isClaudeCodeSession: false)
        XCTAssertEqual(
            Strategy.deletion(of: 3, in: panel, isBrowser: false, at: PHTVPlace(), keyCode: KEY_E, kind: 0, expectsSuggestions: true),
            .init(count: 3))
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
        let winport = "com.phamhungtien.Winport.engine"
        XCTAssertEqual(deletion(in: winport, 4, key: KEY_SPACE), .init(preparation: .placeholder, count: 5))
        XCTAssertEqual(deletion(in: winport, at: PHTVPlace(isNotionCodeBlock: true)).editor, .ordinary)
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
        XCTAssertTrue(profile("com.openai.atlas").containsUnicodeCompound)
        XCTAssertEqual(deletion(in: "com.openai.atlas"), .init(count: 2))
        XCTAssertEqual(deletion(in: "com.openai.atlas", at: addressBar), .init(preparation: .placeholder, count: 3))
    }

    /// Slidepad shows web pages in WebKit, and its web editors (Instagram's
    /// message box) throw away a correction that starts with the placeholder.
    /// Its address field has no inline completion, so Slidepad never needs the
    /// placeholder: not for pages, and not when Accessibility reports a focus
    /// outside the page. Setapp's edition has a name of its own.
    func testSlidepadNeverGetsThePlaceholder() {
        for slidepad in ["com.slidepad.slidepad", "com.slidepad.slidepad-setapp"] {
            XCTAssertEqual(deletion(in: slidepad), .init(count: 2), slidepad)
            XCTAssertEqual(deletion(in: slidepad, at: addressBar), .init(count: 2), slidepad)
        }
        XCTAssertEqual(deletion(in: "com.google.Chrome", at: addressBar), .init(preparation: .placeholder, count: 3))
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
        XCTAssertFalse(PHTVAppDetectionService.completesAddresses(setapp))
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
        XCTAssertEqual(deletion(in: "com.qoder.ide", at: addressBar), .init(count: 2, editor: .commandSurface))
        XCTAssertEqual(deletion(in: "com.qoder.ide"), .init(preparation: .selectingLastLetter, count: 1))
        XCTAssertEqual(deletion(in: "com.google.Chrome", at: addressBar).editor, .ordinary)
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

    /// A field for an address on a page is filled in like any other.
    func testAFieldOnAPageIsNoAddressBar() {
        XCTAssertFalse(PHTVFocusedPlace.isAddressBar(role: "AXTextField", isNamed: true, isInPage: true, isStrict: false))
        // The windows of these browsers are pages themselves.
        for browser in ["org.mozilla.firefox", "app.zen-browser.zen", "com.vivaldi.Vivaldi"] {
            XCTAssertTrue(PHTVAppDetectionService.drawsItselfAsPage(browser), browser)
        }
        for browser in ["com.google.Chrome", "com.apple.Safari", "company.thebrowser.dia"] {
            XCTAssertFalse(PHTVAppDetectionService.drawsItselfAsPage(browser), browser)
        }
    }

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
        XCTAssertEqual(deletion(in: "com.qoder.ide", 4), .init(preparation: .selectingLastLetter, count: 3))
        XCTAssertEqual(deletion(in: "com.apple.TextEdit", 4), .init(preparation: .placeholder, count: 5))
        XCTAssertEqual(deletion(in: "net.whatsapp.WhatsApp", 4), .init(count: 4))
        XCTAssertEqual(deletion(in: "com.apple.TextEdit", 0), .init(count: 0))
    }

    /// Notion gets its text in one piece, but has to be asked for a code block
    /// all the same. There the caller deletes in a way of its own.
    func testNotionIsAskedForCodeBlocks() {
        let codeBlock = PHTVPlace(isNotion: true, isNotionCodeBlock: true)
        XCTAssertEqual(deletion(in: "notion.id", 4, at: codeBlock), .init(count: 4, editor: .notionCodeBlock))
        XCTAssertEqual(deletion(in: "com.google.Chrome", 4, at: codeBlock), .init(count: 4, editor: .notionCodeBlock))
        XCTAssertEqual(deletion(in: "notion.id", 4), .init(preparation: .selectingLastLetter, count: 3))
        XCTAssertEqual(deletion(in: "net.whatsapp.WhatsApp", 4, at: codeBlock).editor, .ordinary)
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
