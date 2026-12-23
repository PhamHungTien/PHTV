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

    func testPhotoshopUsesLowLatencyContextWithoutDisablingVietnamese() {
        for bundleId in ["com.adobe.Photoshop", "com.adobe.PhotoshopBeta", "COM.ADOBE.PHOTOSHOP"] {
            XCTAssertTrue(PHTVAppDetectionService.prefersLowLatencyEventContext(bundleId), bundleId)
            XCTAssertFalse(PHTVAppContextService.shouldDisableVietnamese(forBundleId: bundleId), bundleId)
        }
        for bundleId in ["com.adobe.Reader", "com.apple.TextEdit", "com.google.Chrome"] {
            XCTAssertFalse(PHTVAppDetectionService.prefersLowLatencyEventContext(bundleId), bundleId)
        }
    }

    func testIPhoneMirroringAllowsVietnameseInput() {
        for bundleId in ["com.apple.ScreenContinuity", "com.apple.screencontinuity", "com.apple.apps.launcher"] {
            XCTAssertFalse(
                PHTVAppContextService.shouldDisableVietnamese(forBundleId: bundleId),
                bundleId
            )
        }
    }

    func testOutlookNeedsLegacySpaceCommitFix() {
        XCTAssertTrue(PHTVAppDetectionService.needsLegacySpaceCommitFix("com.microsoft.Outlook"))
        XCTAssertTrue(PHTVAppDetectionService.needsLegacySpaceCommitFix("com.microsoft.outlook"))
        XCTAssertFalse(PHTVAppDetectionService.needsLegacySpaceCommitFix("com.apple.TextEdit"))
    }

    func testOutlookSpaceRestoreEnablesLegacyNonBrowserFix() {
        let plan = PHTVInputStrategyService.processSignalPlan(
            forBundleId: "com.microsoft.Outlook",
            keyCode: Int32(KeyCode.space),
            spaceKeyCode: Int32(KeyCode.space),
            slashKeyCode: Int32(KeyCode.slash),
            extCode: 0,
            backspaceCount: 4,
            newCharCount: 1,
            isBrowserApp: false,
            isSpotlightTarget: false,
            needsPrecomposedBatched: false,
            browserFixEnabled: true
        )

        XCTAssertFalse(plan.shouldSkipSpace)
        XCTAssertTrue(plan.shouldTryLegacyNonBrowserFix)
        XCTAssertFalse(plan.shouldLogSpaceSkip)
    }

    func testRegularNonBrowserSpaceRestoreStillSkipsLegacyNonBrowserFix() {
        let plan = PHTVInputStrategyService.processSignalPlan(
            forBundleId: "com.apple.TextEdit",
            keyCode: Int32(KeyCode.space),
            spaceKeyCode: Int32(KeyCode.space),
            slashKeyCode: Int32(KeyCode.slash),
            extCode: 0,
            backspaceCount: 4,
            newCharCount: 1,
            isBrowserApp: false,
            isSpotlightTarget: false,
            needsPrecomposedBatched: false,
            browserFixEnabled: true
        )

        XCTAssertFalse(plan.shouldSkipSpace)
        XCTAssertFalse(plan.shouldTryLegacyNonBrowserFix)
        XCTAssertTrue(plan.shouldLogSpaceSkip)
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
        let plan = PHTVInputStrategyService.processSignalPlan(
            forBundleId: "com.phamhungtien.Winport.engine",
            keyCode: Int32(KeyCode.space),
            spaceKeyCode: Int32(KeyCode.space),
            slashKeyCode: Int32(KeyCode.slash),
            extCode: 0,
            backspaceCount: 4,
            newCharCount: 1,
            isBrowserApp: false,
            isSpotlightTarget: false,
            needsPrecomposedBatched: true,
            browserFixEnabled: true
        )
        XCTAssertTrue(plan.shouldTryLegacyNonBrowserFix)
        XCTAssertFalse(plan.isNotionApp)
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

    func testLongZaloMacroUsesReliableWholeTextInsertionOnlyForUnicode() {
        let threshold = Int32(PHTVInputStrategyService.reliableWholeTextInsertionThreshold)

        XCTAssertTrue(PHTVInputStrategyService.shouldUseReliableWholeTextInsertion(
            forZaloContext: true,
            macroItemCount: threshold,
            codeTable: Int32(CodeTable.unicode.toIndex())
        ))
        XCTAssertFalse(PHTVInputStrategyService.shouldUseReliableWholeTextInsertion(
            forZaloContext: true,
            macroItemCount: threshold - 1,
            codeTable: Int32(CodeTable.unicode.toIndex())
        ))
        XCTAssertFalse(PHTVInputStrategyService.shouldUseReliableWholeTextInsertion(
            forZaloContext: false,
            macroItemCount: threshold,
            codeTable: Int32(CodeTable.unicode.toIndex())
        ))
        XCTAssertFalse(PHTVInputStrategyService.shouldUseReliableWholeTextInsertion(
            forZaloContext: true,
            macroItemCount: threshold,
            codeTable: Int32(CodeTable.vniWindows.toIndex())
        ))
    }

    func testAtlasUsesStandardBrowserAccentCorrectionPath() {
        let bundleId = "com.openai.atlas"
        let plan = PHTVInputStrategyService.processSignalPlan(
            forBundleId: bundleId,
            keyCode: Int32(KeyCode.eKey),
            spaceKeyCode: Int32(KeyCode.space),
            slashKeyCode: Int32(KeyCode.slash),
            extCode: 0,
            backspaceCount: 2,
            newCharCount: 1,
            isBrowserApp: PHTVAppDetectionService.isBrowserApp(bundleId),
            isSpotlightTarget: false,
            needsPrecomposedBatched: PHTVAppDetectionService.needsPrecomposedBatched(bundleId),
            browserFixEnabled: true
        )

        XCTAssertTrue(PHTVAppDetectionService.containsUnicodeCompound(bundleId))
        XCTAssertTrue(plan.isBrowserFix)
        XCTAssertTrue(plan.shouldTryBrowserAddressBarFix)
        XCTAssertFalse(plan.shouldTryLegacyNonBrowserFix)
    }

    /// Slidepad shows web pages in WebKit, and its web editors (Instagram's
    /// message box) throw away a correction that starts with the placeholder.
    /// Its address field has no inline completion, so Slidepad never needs the
    /// placeholder: not for pages, and not when Accessibility reports a focus
    /// outside the page.
    func testSlidepadNeverGetsThePlaceholderFix() {
        let bundleId = "com.slidepad.slidepad"
        let plan = PHTVInputStrategyService.processSignalPlan(
            forBundleId: bundleId,
            keyCode: 3, // "f" turns "ôi" into "ồi"
            spaceKeyCode: Int32(KeyCode.space),
            slashKeyCode: Int32(KeyCode.slash),
            extCode: 0,
            backspaceCount: 2,
            newCharCount: 2,
            isBrowserApp: PHTVAppDetectionService.isBrowserApp(bundleId),
            isSpotlightTarget: false,
            needsPrecomposedBatched: PHTVAppDetectionService.needsPrecomposedBatched(bundleId),
            browserFixEnabled: true
        )

        XCTAssertTrue(plan.isBrowserFix)
        XCTAssertFalse(plan.shouldTryLegacyNonBrowserFix)
        XCTAssertFalse(PHTVInputStrategyService.shouldCheckAddressBar(
            forBundleId: bundleId, browserAddressBarFixPlanned: plan.shouldTryBrowserAddressBarFix))
        XCTAssertTrue(PHTVInputStrategyService.shouldCheckAddressBar(
            forBundleId: "com.google.Chrome", browserAddressBarFixPlanned: true))

        let backspacePlan = PHTVInputStrategyService.resolvedBackspacePlan(
            forBrowserAddressBarFix: plan.shouldTryBrowserAddressBarFix,
            addressBarDetected: false,
            googleSheetsContext: false,
            legacyNonBrowserFix: plan.shouldTryLegacyNonBrowserFix,
            containsUnicodeCompound: PHTVAppDetectionService.containsUnicodeCompound(bundleId),
            notionCodeBlockDetected: false,
            backspaceCount: 2,
            maxBuffer: EngineSignalCode.maxBuffer)
        XCTAssertEqual(backspacePlan.adjustmentAction, PHTVBackspaceAdjustmentAction.none.rawValue)
        XCTAssertEqual(backspacePlan.sanitizedBackspaceCount, 2)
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

        let plan = PHTVInputStrategyService.processSignalPlan(
            forBundleId: setapp,
            keyCode: 19, // VNI "2" turns "ôi" into "ồi"
            spaceKeyCode: Int32(KeyCode.space),
            slashKeyCode: Int32(KeyCode.slash),
            extCode: 0,
            backspaceCount: 2,
            newCharCount: 2,
            isBrowserApp: PHTVAppDetectionService.isBrowserApp(setapp),
            isSpotlightTarget: false,
            needsPrecomposedBatched: PHTVAppDetectionService.needsPrecomposedBatched(setapp),
            browserFixEnabled: true
        )
        XCTAssertFalse(plan.shouldTryLegacyNonBrowserFix)
        XCTAssertFalse(PHTVInputStrategyService.shouldCheckAddressBar(
            forBundleId: setapp, browserAddressBarFixPlanned: plan.shouldTryBrowserAddressBarFix))

        // Other Setapp apps resolve like their direct editions too.
        XCTAssertEqual(PHTVCompatibilityProfileResolver.resolve(forBundleId: "com.tinyspeck.slackmacgap-setapp").kind,
                       PHTVCompatibilityProfileResolver.resolve(forBundleId: "com.tinyspeck.slackmacgap").kind)
    }

    func testQoderQuestUsesPlainReplacementWhileEditorKeepsFallback() {
        let bundleId = "com.qoder.ide"
        let signalPlan = PHTVInputStrategyService.processSignalPlan(
            forBundleId: bundleId,
            keyCode: Int32(KeyCode.eKey),
            spaceKeyCode: Int32(KeyCode.space),
            slashKeyCode: Int32(KeyCode.slash),
            extCode: 0,
            backspaceCount: 2,
            newCharCount: 1,
            isBrowserApp: PHTVAppDetectionService.isBrowserApp(bundleId),
            isSpotlightTarget: false,
            needsPrecomposedBatched: PHTVAppDetectionService.needsPrecomposedBatched(bundleId),
            browserFixEnabled: true
        )

        XCTAssertTrue(PHTVAppDetectionService.isVSCodeFamilyApp(bundleId))
        XCTAssertTrue(PHTVAppDetectionService.containsUnicodeCompound(bundleId))
        XCTAssertTrue(PHTVAppDetectionService.usesHybridBrowserEditorFix(bundleId))
        XCTAssertTrue(signalPlan.shouldTryBrowserAddressBarFix)
        XCTAssertTrue(signalPlan.shouldTryLegacyNonBrowserFix)

        let plainQuestReplacement =
            PHTVInputStrategyService.shouldUsePacedHybridCommandSurfaceReplacement(
                forBundleId: bundleId,
                addressBarDetected: true)
        XCTAssertTrue(plainQuestReplacement)

        let questPlan = PHTVInputStrategyService.resolvedBackspacePlan(
            forBrowserAddressBarFix:
                signalPlan.shouldTryBrowserAddressBarFix && !plainQuestReplacement,
            addressBarDetected: true,
            googleSheetsContext: false,
            legacyNonBrowserFix:
                signalPlan.shouldTryLegacyNonBrowserFix && !plainQuestReplacement,
            containsUnicodeCompound: true,
            notionCodeBlockDetected: false,
            backspaceCount: 2,
            maxBuffer: 20
        )
        XCTAssertEqual(
            questPlan.adjustmentAction,
            PHTVBackspaceAdjustmentAction.none.rawValue
        )
        XCTAssertEqual(questPlan.adjustedBackspaceCount, 2)

        XCTAssertFalse(
            PHTVInputStrategyService.shouldUsePacedHybridCommandSurfaceReplacement(
                forBundleId: bundleId,
                addressBarDetected: false)
        )
        XCTAssertFalse(
            PHTVInputStrategyService.shouldUsePacedHybridCommandSurfaceReplacement(
                forBundleId: "com.google.Chrome",
                addressBarDetected: true)
        )

        let editorPlan = PHTVInputStrategyService.resolvedBackspacePlan(
            forBrowserAddressBarFix: signalPlan.shouldTryBrowserAddressBarFix,
            addressBarDetected: false,
            googleSheetsContext: false,
            legacyNonBrowserFix: signalPlan.shouldTryLegacyNonBrowserFix,
            containsUnicodeCompound: true,
            notionCodeBlockDetected: false,
            backspaceCount: 2,
            maxBuffer: 20
        )
        XCTAssertEqual(
            editorPlan.adjustmentAction,
            PHTVBackspaceAdjustmentAction.sendShiftLeftThenBackspace.rawValue
        )
        XCTAssertEqual(editorPlan.adjustedBackspaceCount, 1)
    }

    func testHybridCommandSurfaceStabilizationIsNarrowlyScoped() {
        XCTAssertEqual(
            PHTVInputStrategyService.syntheticEventSettleDelayUs(
                forBundleId: "com.qoder.ide",
                addressBarDetected: true),
            PHTVInputStrategyService.hybridCommandSurfaceSettleDelayUs
        )
        XCTAssertEqual(
            PHTVInputStrategyService.syntheticEventSettleDelayUs(
                forBundleId: "com.qoder.ide",
                addressBarDetected: false),
            0
        )
        XCTAssertEqual(
            PHTVInputStrategyService.syntheticEventSettleDelayUs(
                forBundleId: "com.google.Chrome",
                addressBarDetected: true),
            0
        )
    }

    func testStrictAddressBarDetectionRejectsGenericTextFieldOutsideWebArea() {
        XCTAssertFalse(
            PHTVAccessibilityService.addressBarClassification(
                role: "AXTextField",
                positiveKeywordMatch: false,
                foundWebArea: false,
                strictDetection: true
            )
        )
    }

    func testStrictAddressBarDetectionStillAcceptsOmniboxKeywordMatch() {
        XCTAssertTrue(
            PHTVAccessibilityService.addressBarClassification(
                role: "AXTextField",
                positiveKeywordMatch: true,
                foundWebArea: false,
                strictDetection: true
            )
        )
    }

    func testLegacyAddressBarDetectionKeepsFallbackForGenericTextField() {
        XCTAssertTrue(
            PHTVAccessibilityService.addressBarClassification(
                role: "AXTextField",
                positiveKeywordMatch: false,
                foundWebArea: false,
                strictDetection: false
            )
        )
    }

    // Cốc Cốc: AXRow/AXList/AXGroup (search-history dropdown items) must NOT be
    // treated as address bars in strict mode — this prevented the browser fix from
    // incorrectly firing inside suggestion/history fields.
    func testStrictAddressBarDetectionRejectsUnknownRoleOutsideWebArea() {
        for role in ["AXRow", "AXList", "AXOutline", "AXGroup", "AXStaticText", "AXMenuItem"] {
            XCTAssertFalse(
                PHTVAccessibilityService.addressBarClassification(
                    role: role,
                    positiveKeywordMatch: false,
                    foundWebArea: false,
                    strictDetection: true
                ),
                "Expected strict mode to reject role '\(role)' as address bar"
            )
        }
    }

    func testLegacyAddressBarDetectionAcceptsUnknownRoleAsAddressBar() {
        for role in ["AXRow", "AXList", "AXOutline", "AXGroup"] {
            XCTAssertTrue(
                PHTVAccessibilityService.addressBarClassification(
                    role: role,
                    positiveKeywordMatch: false,
                    foundWebArea: false,
                    strictDetection: false
                ),
                "Expected non-strict mode to accept role '\(role)' as potential address bar"
            )
        }
    }

    func testComboBoxAlwaysAddressBarRegardlessOfStrictMode() {
        XCTAssertTrue(PHTVAccessibilityService.addressBarClassification(
            role: "AXComboBox", positiveKeywordMatch: false, foundWebArea: false, strictDetection: true
        ))
        XCTAssertTrue(PHTVAccessibilityService.addressBarClassification(
            role: "AXComboBox", positiveKeywordMatch: false, foundWebArea: false, strictDetection: false
        ))
    }

    func testUnicodeCompoundLegacyBackspaceUsesSelectionOverwritePlan() {
        let plan = PHTVInputStrategyService.resolvedBackspacePlan(
            forBrowserAddressBarFix: false,
            addressBarDetected: false,
            googleSheetsContext: false,
            legacyNonBrowserFix: true,
            containsUnicodeCompound: true,
            notionCodeBlockDetected: false,
            backspaceCount: 4,
            maxBuffer: 20
        )

        XCTAssertEqual(
            plan.adjustmentAction,
            PHTVBackspaceAdjustmentAction.sendShiftLeftThenBackspace.rawValue
        )
        XCTAssertEqual(plan.adjustedBackspaceCount, 3)
        XCTAssertEqual(plan.sanitizedBackspaceCount, 3)
    }

    func testGoogleSheetsUsesPlaceholderAndExtraDeletionForAutocomplete() {
        let plan = PHTVInputStrategyService.resolvedBackspacePlan(
            forBrowserAddressBarFix: true,
            addressBarDetected: false,
            googleSheetsContext: true,
            legacyNonBrowserFix: false,
            containsUnicodeCompound: false,
            notionCodeBlockDetected: false,
            backspaceCount: 1,
            maxBuffer: 20
        )

        XCTAssertEqual(
            plan.adjustmentAction,
            PHTVBackspaceAdjustmentAction.sendEmptyCharacter.rawValue
        )
        XCTAssertEqual(plan.adjustedBackspaceCount, 2)
        XCTAssertEqual(plan.sanitizedBackspaceCount, 2)
    }

    // Notion is a precomposedBatched app (isSpecialApp=true), but the legacy fix
    // must still be enabled so that code block inspection in PHTVEventCallbackService
    // is not skipped due to the !isSpecialApp gate.
    func testNotionPrecomposedBatchedStillEnablesLegacyNonBrowserFix() {
        let plan = PHTVInputStrategyService.processSignalPlan(
            forBundleId: "notion.id",
            keyCode: Int32(KeyCode.vKey),
            spaceKeyCode: Int32(KeyCode.space),
            slashKeyCode: Int32(KeyCode.slash),
            extCode: 0,
            backspaceCount: 4,
            newCharCount: 1,
            isBrowserApp: false,
            isSpotlightTarget: false,
            needsPrecomposedBatched: true,
            browserFixEnabled: true
        )

        XCTAssertTrue(plan.isNotionApp, "bundle notion.id must be flagged isNotionApp")
        XCTAssertTrue(plan.isSpecialApp, "precomposedBatched makes Notion a special app")
        // The legacy fix bypass (!isSpecialApp || isNotionApp) must still be true
        // so that the event callback can enter the code block inspection path.
        XCTAssertTrue(plan.shouldTryLegacyNonBrowserFix)
    }

    func testNotionCodeBlockKeepsFullBackspaceCountForTypeover() {
        // CodeMirror code blocks drop synthetic backspaces and the old
        // select+delete key combo raced. The plan hands the FULL count to the
        // caller, which deletes via AX select + type-over (with paced HID
        // backspaces as fallback), so no key-event adjustment applies here.
        let plan = PHTVInputStrategyService.resolvedBackspacePlan(
            forBrowserAddressBarFix: false,
            addressBarDetected: false,
            googleSheetsContext: false,
            legacyNonBrowserFix: true,
            containsUnicodeCompound: false,
            notionCodeBlockDetected: true,
            backspaceCount: 4,
            maxBuffer: 20
        )

        XCTAssertEqual(
            plan.adjustmentAction,
            PHTVBackspaceAdjustmentAction.none.rawValue
        )
        XCTAssertEqual(plan.adjustedBackspaceCount, 4)
        XCTAssertEqual(plan.sanitizedBackspaceCount, 4)
    }

    func testNotionPrefersDecodedCharacterSendOverStepByStepReplay() {
        let plan = PHTVInputStrategyService.characterSendPlan(
            forSpotlightTarget: false,
            cliTarget: false,
            globalStepByStep: false,
            appNeedsStepByStep: PHTVAppDetectionService.needsStepByStep("notion.id"),
            appNeedsPrecomposedBatched: PHTVAppDetectionService.needsPrecomposedBatched("notion.id"),
            keyCode: Int32(KeyCode.vKey),
            engineCode: EngineSignalCode.willProcess,
            restoreCode: EngineSignalCode.restore,
            restoreAndStartNewSessionCode: EngineSignalCode.restoreAndStartNewSession,
            enterKeyCode: Int32(KeyCode.enter),
            returnKeyCode: Int32(KeyCode.returnKey)
        )

        XCTAssertFalse(plan.useStepByStepCharacterSend)
        XCTAssertFalse(plan.shouldSendRestoreTriggerKey)
    }

    func testNotionMacrosPreferDecodedCharacterSendOverStepByStepReplay() {
        let plan = PHTVInputStrategyService.macroPlan(
            forPostToHIDTap: false,
            appIsSpotlightLike: false,
            browserFixEnabled: false,
            originalBackspaceCount: 0,
            cliTarget: false,
            globalStepByStep: false,
            appNeedsStepByStep: PHTVAppDetectionService.needsStepByStep("notion.id"),
            appNeedsPrecomposedBatched: PHTVAppDetectionService.needsPrecomposedBatched("notion.id")
        )

        XCTAssertFalse(plan.useStepByStepSend)
    }

    func testEnglishRestorePrefersDecodedCharacterSendEvenWhenStepByStepIsEnabled() {
        let plan = PHTVInputStrategyService.characterSendPlan(
            forSpotlightTarget: false,
            cliTarget: false,
            globalStepByStep: true,
            appNeedsStepByStep: true,
            appNeedsPrecomposedBatched: false,
            keyCode: Int32(KeyCode.space),
            engineCode: EngineSignalCode.restore,
            restoreCode: EngineSignalCode.restore,
            restoreAndStartNewSessionCode: EngineSignalCode.restoreAndStartNewSession,
            enterKeyCode: Int32(KeyCode.enter),
            returnKeyCode: Int32(KeyCode.returnKey)
        )

        XCTAssertFalse(plan.useStepByStepCharacterSend)
        XCTAssertFalse(plan.shouldSendRestoreTriggerKey)
    }

    func testCliRestorePrefersDecodedCharacterSend() {
        let plan = PHTVInputStrategyService.characterSendPlan(
            forSpotlightTarget: false,
            cliTarget: true,
            globalStepByStep: true,
            appNeedsStepByStep: true,
            appNeedsPrecomposedBatched: false,
            keyCode: Int32(KeyCode.space),
            engineCode: EngineSignalCode.restore,
            restoreCode: EngineSignalCode.restore,
            restoreAndStartNewSessionCode: EngineSignalCode.restoreAndStartNewSession,
            enterKeyCode: Int32(KeyCode.enter),
            returnKeyCode: Int32(KeyCode.returnKey)
        )

        XCTAssertFalse(plan.useStepByStepCharacterSend)
        XCTAssertFalse(plan.shouldSendRestoreTriggerKey)
    }

    func testCliWillProcessPrefersDecodedCharacterSend() {
        let plan = PHTVInputStrategyService.characterSendPlan(
            forSpotlightTarget: false,
            cliTarget: true,
            globalStepByStep: true,
            appNeedsStepByStep: true,
            appNeedsPrecomposedBatched: false,
            keyCode: Int32(KEY_F),
            engineCode: EngineSignalCode.willProcess,
            restoreCode: EngineSignalCode.restore,
            restoreAndStartNewSessionCode: EngineSignalCode.restoreAndStartNewSession,
            enterKeyCode: Int32(KeyCode.enter),
            returnKeyCode: Int32(KeyCode.returnKey)
        )

        XCTAssertFalse(plan.useStepByStepCharacterSend)
        XCTAssertFalse(plan.shouldSendRestoreTriggerKey)
    }

    func testCliOwnsPrintableKeysWithoutControlModifiers() {
        XCTAssertTrue(PHTVInputStrategyService.shouldOwnCliPrintableKey(
            forCliTarget: true,
            printableKey: true,
            otherControlKey: false,
            navigationKey: false
        ))
    }

    func testCliDoesNotOwnShortcutsOrNavigationKeys() {
        XCTAssertFalse(PHTVInputStrategyService.shouldOwnCliPrintableKey(
            forCliTarget: true,
            printableKey: true,
            otherControlKey: true,
            navigationKey: false
        ))
        XCTAssertFalse(PHTVInputStrategyService.shouldOwnCliPrintableKey(
            forCliTarget: true,
            printableKey: true,
            otherControlKey: false,
            navigationKey: true
        ))
        XCTAssertFalse(PHTVInputStrategyService.shouldOwnCliPrintableKey(
            forCliTarget: false,
            printableKey: true,
            otherControlKey: false,
            navigationKey: false
        ))
    }
}
