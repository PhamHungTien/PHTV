//
//  PHTVInputStrategyService.swift
//  PHTV
//
//  Centralized boolean decision matrix for browser/non-browser input fixes.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

@objc
enum PHTVBackspaceAdjustmentAction: Int32 {
    case none = 0
    case sendEmptyCharacter = 1
    case sendShiftLeftThenBackspace = 2
}

@objc
enum PHTVSyncKeyAction: Int32 {
    case none = 0
    case clear = 1
    case pop = 2
    case popAndSendBackspace = 3
    case insertOne = 4
}

@objc
enum PHTVEngineSignalAction: Int32 {
    case none = 0
    case doNothing = 1
    case processSignal = 2
    case replaceMacro = 3
}

private struct PHTVBackspaceAdjustment {
    let action: Int32
    let adjustedBackspaceCount: Int32
}

@objcMembers
final class PHTVResolvedBackspacePlanBox: NSObject {
    let adjustmentAction: Int32
    let adjustedBackspaceCount: Int32
    let sanitizedBackspaceCount: Int32
    let isSafetyClampApplied: Bool

    init(
        adjustmentAction: Int32,
        adjustedBackspaceCount: Int32,
        sanitizedBackspaceCount: Int32,
        isSafetyClampApplied: Bool
    ) {
        self.adjustmentAction = adjustmentAction
        self.adjustedBackspaceCount = adjustedBackspaceCount
        self.sanitizedBackspaceCount = sanitizedBackspaceCount
        self.isSafetyClampApplied = isSafetyClampApplied
    }
}

@objcMembers
final class PHTVCharacterSendPlanBox: NSObject {
    let deferBackspaceToAX: Bool
    let useStepByStepCharacterSend: Bool
    let shouldSendRestoreTriggerKey: Bool
    let shouldStartNewSessionAfterSend: Bool

    init(
        deferBackspaceToAX: Bool,
        useStepByStepCharacterSend: Bool,
        shouldSendRestoreTriggerKey: Bool,
        shouldStartNewSessionAfterSend: Bool
    ) {
        self.deferBackspaceToAX = deferBackspaceToAX
        self.useStepByStepCharacterSend = useStepByStepCharacterSend
        self.shouldSendRestoreTriggerKey = shouldSendRestoreTriggerKey
        self.shouldStartNewSessionAfterSend = shouldStartNewSessionAfterSend
    }
}

@objcMembers
final class PHTVMacroPlanBox: NSObject {
    let isSpotlightLikeTarget: Bool
    let shouldTryAXReplacement: Bool
    let shouldApplyBrowserFix: Bool
    let adjustedBackspaceCount: Int32
    let useStepByStepSend: Bool
    let shouldSendTriggerKey: Bool

    init(
        isSpotlightLikeTarget: Bool,
        shouldTryAXReplacement: Bool,
        shouldApplyBrowserFix: Bool,
        adjustedBackspaceCount: Int32,
        useStepByStepSend: Bool,
        shouldSendTriggerKey: Bool
    ) {
        self.isSpotlightLikeTarget = isSpotlightLikeTarget
        self.shouldTryAXReplacement = shouldTryAXReplacement
        self.shouldApplyBrowserFix = shouldApplyBrowserFix
        self.adjustedBackspaceCount = adjustedBackspaceCount
        self.useStepByStepSend = useStepByStepSend
        self.shouldSendTriggerKey = shouldSendTriggerKey
    }
}

private struct PHTVInputStrategy {
    let isSpecialApp: Bool
    let isPotentialShortcut: Bool
    let isBrowserFix: Bool
    let shouldSkipSpace: Bool
    let shouldTryBrowserAddressBarFix: Bool
    let shouldTryLegacyNonBrowserFix: Bool
    let shouldLogSpaceSkip: Bool
}

@objcMembers
final class PHTVProcessSignalPlanBox: NSObject {
    let shouldBypassForFigma: Bool
    let isNotionApp: Bool
    let isSpecialApp: Bool
    let isPotentialShortcut: Bool
    let isBrowserFix: Bool
    let shouldSkipSpace: Bool
    let shouldTryBrowserAddressBarFix: Bool
    let shouldTryLegacyNonBrowserFix: Bool
    let shouldLogSpaceSkip: Bool

    init(
        shouldBypassForFigma: Bool,
        isNotionApp: Bool,
        isSpecialApp: Bool,
        isPotentialShortcut: Bool,
        isBrowserFix: Bool,
        shouldSkipSpace: Bool,
        shouldTryBrowserAddressBarFix: Bool,
        shouldTryLegacyNonBrowserFix: Bool,
        shouldLogSpaceSkip: Bool
    ) {
        self.shouldBypassForFigma = shouldBypassForFigma
        self.isNotionApp = isNotionApp
        self.isSpecialApp = isSpecialApp
        self.isPotentialShortcut = isPotentialShortcut
        self.isBrowserFix = isBrowserFix
        self.shouldSkipSpace = shouldSkipSpace
        self.shouldTryBrowserAddressBarFix = shouldTryBrowserAddressBarFix
        self.shouldTryLegacyNonBrowserFix = shouldTryLegacyNonBrowserFix
        self.shouldLogSpaceSkip = shouldLogSpaceSkip
    }
}

@objcMembers
final class PHTVInputStrategyService: NSObject {
    static let reliableWholeTextInsertionThreshold = 128
    /// One renderer frame plus a small scheduling margin. Hybrid Chromium
    /// command surfaces can otherwise receive the next physical key before
    /// their synthetic delete-and-insert transaction has committed.
    static let hybridCommandSurfaceSettleDelayUs: UInt64 = 20_000

    @objc(syntheticEventSettleDelayUsForBundleId:addressBarDetected:)
    class func syntheticEventSettleDelayUs(
        forBundleId bundleId: String?,
        addressBarDetected: Bool
    ) -> UInt64 {
        guard addressBarDetected,
              PHTVAppDetectionService.usesHybridBrowserEditorFix(bundleId) else {
            return 0
        }
        return hybridCommandSurfaceSettleDelayUs
    }

    /// Qoder Quest reports an address-bar-shaped accessibility context even
    /// though its prompt behaves like a normal Chromium editor. Applying the
    /// browser placeholder correction there inserts an empty character and
    /// increments the delete count, which can remove parts of the next word.
    @objc(shouldUsePacedHybridCommandSurfaceReplacementForBundleId:addressBarDetected:)
    class func shouldUsePacedHybridCommandSurfaceReplacement(
        forBundleId bundleId: String?,
        addressBarDetected: Bool
    ) -> Bool {
        addressBarDetected && PHTVAppDetectionService.usesHybridBrowserEditorFix(bundleId)
    }

    @objc(shouldOwnCliPrintableKeyForCliTarget:printableKey:otherControlKey:navigationKey:)
    class func shouldOwnCliPrintableKey(
        forCliTarget isCliTarget: Bool,
        printableKey isPrintableKey: Bool,
        otherControlKey hasOtherControlKey: Bool,
        navigationKey isNavigationKey: Bool
    ) -> Bool {
        isCliTarget &&
            isPrintableKey &&
            !hasOtherControlKey &&
            !isNavigationKey
    }

    private class func strategy(
        forSpaceKey isSpaceKey: Bool,
        slashKey isSlashKey: Bool,
        extCode: Int32,
        backspaceCount: Int32,
        isBrowserApp: Bool,
        isSpotlightTarget: Bool,
        needsPrecomposedBatched: Bool,
        browserFixEnabled: Bool,
        isNotionApp: Bool,
        needsLegacySpaceCommitFix: Bool,
        usesHybridBrowserEditorFix: Bool
    ) -> PHTVInputStrategy {
        let isSpecialApp = isSpotlightTarget || needsPrecomposedBatched
        let isPotentialShortcut = isSlashKey
        let isBrowserFix = browserFixEnabled && isBrowserApp

        let isSpaceRestore = isSpaceKey && backspaceCount > 0
        let shouldSkipSpace = isSpaceKey && !isSpaceRestore
        let shouldUseLegacyFix = !isBrowserApp || usesHybridBrowserEditorFix

        let shouldTryBrowserAddressBarFix =
            isBrowserFix &&
            extCode != 4 &&
            backspaceCount > 0 &&
            !isSpecialApp &&
            !shouldSkipSpace &&
            !isPotentialShortcut

        let shouldTryLegacyNonBrowserFix =
            browserFixEnabled &&
            extCode != 4 &&
            backspaceCount > 0 &&
            (!isSpecialApp || isNotionApp) &&
            // Some editors (notably Outlook) need the placeholder+delete cycle
            // even when Space is the commit key.
            (!isSpaceKey || needsLegacySpaceCommitFix) &&
            !isPotentialShortcut &&
            shouldUseLegacyFix

        let shouldLogSpaceSkip =
            isSpaceKey &&
            browserFixEnabled &&
            extCode != 4 &&
            !isSpecialApp &&
            !needsLegacySpaceCommitFix

        return PHTVInputStrategy(
            isSpecialApp: isSpecialApp,
            isPotentialShortcut: isPotentialShortcut,
            isBrowserFix: isBrowserFix,
            shouldSkipSpace: shouldSkipSpace,
            shouldTryBrowserAddressBarFix: shouldTryBrowserAddressBarFix,
            shouldTryLegacyNonBrowserFix: shouldTryLegacyNonBrowserFix,
            shouldLogSpaceSkip: shouldLogSpaceSkip
        )
    }

    private class func backspaceAdjustment(
        forBrowserAddressBarFix shouldTryBrowserAddressBarFix: Bool,
        addressBarDetected isAddressBarDetected: Bool,
        googleSheetsContext: Bool,
        legacyNonBrowserFix shouldTryLegacyNonBrowserFix: Bool,
        containsUnicodeCompound: Bool,
        notionCodeBlockDetected isNotionCodeBlockDetected: Bool,
        backspaceCount: Int32
    ) -> PHTVBackspaceAdjustment {
        guard backspaceCount > 0 else {
            return PHTVBackspaceAdjustment(
                action: PHTVBackspaceAdjustmentAction.none.rawValue,
                adjustedBackspaceCount: max(0, backspaceCount)
            )
        }

        if googleSheetsContext {
            // Sheets may represent autocomplete as a selected suffix or only
            // draw it on its canvas. A placeholder normalizes both states:
            // it replaces/dismisses the suggestion, then +1 deletes it before
            // the engine's original replacement backspaces run.
            return PHTVBackspaceAdjustment(
                action: PHTVBackspaceAdjustmentAction.sendEmptyCharacter.rawValue,
                adjustedBackspaceCount: backspaceCount + 1
            )
        }

        if shouldTryBrowserAddressBarFix && isAddressBarDetected {
            return PHTVBackspaceAdjustment(
                action: PHTVBackspaceAdjustmentAction.sendEmptyCharacter.rawValue,
                adjustedBackspaceCount: backspaceCount + 1
            )
        }

        if shouldTryLegacyNonBrowserFix && isNotionCodeBlockDetected {
            // CodeMirror code blocks drop synthetic events arriving within one
            // render frame. The caller sends the full count as paced plain
            // backspaces instead of the select+delete combo, which raced.
            return PHTVBackspaceAdjustment(
                action: PHTVBackspaceAdjustmentAction.none.rawValue,
                adjustedBackspaceCount: backspaceCount
            )
        }

        if shouldTryLegacyNonBrowserFix {
            if containsUnicodeCompound {
                return PHTVBackspaceAdjustment(
                    action: PHTVBackspaceAdjustmentAction.sendShiftLeftThenBackspace.rawValue,
                    adjustedBackspaceCount: backspaceCount - 1
                )
            }
            return PHTVBackspaceAdjustment(
                action: PHTVBackspaceAdjustmentAction.sendEmptyCharacter.rawValue,
                adjustedBackspaceCount: backspaceCount + 1
            )
        }

        return PHTVBackspaceAdjustment(
            action: PHTVBackspaceAdjustmentAction.none.rawValue,
            adjustedBackspaceCount: backspaceCount
        )
    }

    @objc(characterSendPlanForSpotlightTarget:cliTarget:globalStepByStep:appNeedsStepByStep:appNeedsPrecomposedBatched:keyCode:engineCode:restoreCode:restoreAndStartNewSessionCode:enterKeyCode:returnKeyCode:)
    class func characterSendPlan(
        forSpotlightTarget isSpotlightTarget: Bool,
        cliTarget isCliTarget: Bool,
        globalStepByStep globalStepByStepEnabled: Bool,
        appNeedsStepByStep appNeedsStepByStepEnabled: Bool,
        appNeedsPrecomposedBatched appNeedsPrecomposedBatchedEnabled: Bool,
        keyCode: Int32,
        engineCode: Int32,
        restoreCode: Int32,
        restoreAndStartNewSessionCode: Int32,
        enterKeyCode: Int32,
        returnKeyCode: Int32
    ) -> PHTVCharacterSendPlanBox {
        let isRestoreSignal =
            engineCode == restoreCode ||
            engineCode == restoreAndStartNewSessionCode
        let isAutoEnglishWithEnter =
            engineCode == restoreAndStartNewSessionCode &&
            (keyCode == enterKeyCode || keyCode == returnKeyCode)

        // Restore signals and CLI targets should send the finalized Unicode
        // string. Replaying raw key states can re-trigger Telex transforms or
        // interleave with fast terminal input.
        let shouldPreferDecodedStringSend =
            isCliTarget ||
            appNeedsPrecomposedBatchedEnabled ||
            isRestoreSignal

        let useStepByStepCharacterSend =
            !isSpotlightTarget &&
            !shouldPreferDecodedStringSend &&
            (isCliTarget ||
             globalStepByStepEnabled ||
             appNeedsStepByStepEnabled ||
             isAutoEnglishWithEnter)

        let shouldSendRestoreTriggerKey =
            useStepByStepCharacterSend &&
            (engineCode == restoreCode || engineCode == restoreAndStartNewSessionCode)

        return PHTVCharacterSendPlanBox(
            deferBackspaceToAX: isSpotlightTarget,
            useStepByStepCharacterSend: useStepByStepCharacterSend,
            shouldSendRestoreTriggerKey: shouldSendRestoreTriggerKey,
            shouldStartNewSessionAfterSend: useStepByStepCharacterSend && engineCode == restoreAndStartNewSessionCode
        )
    }

    private class func sanitizedBackspaceCount(
        forAdjustedCount adjustedCount: Int32,
        maxBuffer: Int32,
        safetyLimit: Int32
    ) -> Int32 {
        var count = max(0, adjustedCount)
        count = min(count, maxBuffer)
        count = min(count, safetyLimit)
        return count
    }

    @objc(resolvedBackspacePlanForBrowserAddressBarFix:addressBarDetected:googleSheetsContext:legacyNonBrowserFix:containsUnicodeCompound:notionCodeBlockDetected:backspaceCount:maxBuffer:safetyLimit:)
    class func resolvedBackspacePlan(
        forBrowserAddressBarFix shouldTryBrowserAddressBarFix: Bool,
        addressBarDetected isAddressBarDetected: Bool,
        googleSheetsContext: Bool,
        legacyNonBrowserFix shouldTryLegacyNonBrowserFix: Bool,
        containsUnicodeCompound: Bool,
        notionCodeBlockDetected isNotionCodeBlockDetected: Bool,
        backspaceCount: Int32,
        maxBuffer: Int32,
        safetyLimit: Int32
    ) -> PHTVResolvedBackspacePlanBox {
        let adjustment = backspaceAdjustment(
            forBrowserAddressBarFix: shouldTryBrowserAddressBarFix,
            addressBarDetected: isAddressBarDetected,
            googleSheetsContext: googleSheetsContext,
            legacyNonBrowserFix: shouldTryLegacyNonBrowserFix,
            containsUnicodeCompound: containsUnicodeCompound,
            notionCodeBlockDetected: isNotionCodeBlockDetected,
            backspaceCount: backspaceCount
        )
        let sanitized = sanitizedBackspaceCount(
            forAdjustedCount: adjustment.adjustedBackspaceCount,
            maxBuffer: maxBuffer,
            safetyLimit: safetyLimit
        )
        let isSafetyClampApplied = adjustment.adjustedBackspaceCount > safetyLimit

        return PHTVResolvedBackspacePlanBox(
            adjustmentAction: adjustment.action,
            adjustedBackspaceCount: adjustment.adjustedBackspaceCount,
            sanitizedBackspaceCount: sanitized,
            isSafetyClampApplied: isSafetyClampApplied
        )
    }

    @objc(shouldTemporarilyUseUnicodeCodeTableForCurrentCodeTable:spotlightActive:spotlightLikeApp:)
    class func shouldTemporarilyUseUnicodeCodeTable(
        forCurrentCodeTable currentCodeTable: Int32,
        spotlightActive: Bool,
        spotlightLikeApp: Bool
    ) -> Bool {
        return currentCodeTable == 3 && (spotlightActive || spotlightLikeApp)
    }

    @objc(macroPlanForPostToHIDTap:appIsSpotlightLike:browserFixEnabled:originalBackspaceCount:cliTarget:globalStepByStep:appNeedsStepByStep:appNeedsPrecomposedBatched:)
    class func macroPlan(
        forPostToHIDTap postToHIDTap: Bool,
        appIsSpotlightLike: Bool,
        browserFixEnabled: Bool,
        originalBackspaceCount: Int32,
        cliTarget: Bool,
        globalStepByStep: Bool,
        appNeedsStepByStep: Bool,
        appNeedsPrecomposedBatched: Bool
    ) -> PHTVMacroPlanBox {
        let isSpotlightLikeTarget = postToHIDTap || appIsSpotlightLike
        let shouldApplyBrowserFix = browserFixEnabled
        let adjustedBackspaceCount = originalBackspaceCount + (shouldApplyBrowserFix ? 1 : 0)
        let shouldPreferDecodedStringSend = appNeedsPrecomposedBatched && !cliTarget
        let useStepByStepSend =
            !shouldPreferDecodedStringSend &&
            (cliTarget || globalStepByStep || appNeedsStepByStep)

        return PHTVMacroPlanBox(
            isSpotlightLikeTarget: isSpotlightLikeTarget,
            shouldTryAXReplacement: isSpotlightLikeTarget,
            shouldApplyBrowserFix: shouldApplyBrowserFix,
            adjustedBackspaceCount: adjustedBackspaceCount,
            useStepByStepSend: useStepByStepSend,
            shouldSendTriggerKey: !isSpotlightLikeTarget
        )
    }

    @objc(shouldUseReliableWholeTextInsertionForZaloContext:macroItemCount:codeTable:)
    class func shouldUseReliableWholeTextInsertion(
        forZaloContext isZaloContext: Bool,
        macroItemCount: Int32,
        codeTable: Int32
    ) -> Bool {
        isZaloContext &&
            codeTable == Int32(CodeTable.unicode.toIndex()) &&
            macroItemCount >= Int32(reliableWholeTextInsertionThreshold)
    }

    @objc(syncKeyActionForCodeTable:extCode:hasSyncKey:syncKeyBackValue:containsUnicodeCompound:)
    class func syncKeyAction(
        forCodeTable codeTable: Int32,
        extCode: Int32,
        hasSyncKey: Bool,
        syncKeyBackValue: Int32,
        containsUnicodeCompound: Bool
    ) -> Int32 {
        let isDoubleCode = (codeTable == 2 || codeTable == 3)
        guard isDoubleCode else {
            return PHTVSyncKeyAction.none.rawValue
        }

        switch extCode {
        case 1:
            return PHTVSyncKeyAction.clear.rawValue
        case 2:
            guard hasSyncKey else {
                return PHTVSyncKeyAction.none.rawValue
            }
            if syncKeyBackValue > 1 && (codeTable == 2 || !containsUnicodeCompound) {
                return PHTVSyncKeyAction.popAndSendBackspace.rawValue
            }
            return PHTVSyncKeyAction.pop.rawValue
        case 3:
            return PHTVSyncKeyAction.insertOne.rawValue
        default:
            return PHTVSyncKeyAction.none.rawValue
        }
    }

    private class func shouldBypassSpaceForFigma(
        withBundleId bundleId: String?,
        keyCode: Int32,
        backspaceCount: Int32,
        newCharCount: Int32,
        spaceKeyCode: Int32
    ) -> Bool {
        guard keyCode == spaceKeyCode else {
            return false
        }
        guard backspaceCount == 0, newCharCount == 1 else {
            return false
        }
        return bundleId == "com.figma.Desktop"
    }

    /// The address-bar check only matters where the address field completes
    /// inline. Slidepad's does not, and a wrong Accessibility answer there
    /// would put the placeholder into the page.
    @objc(shouldCheckAddressBarForBundleId:browserAddressBarFixPlanned:)
    class func shouldCheckAddressBar(forBundleId bundleId: String?,
                                     browserAddressBarFixPlanned: Bool) -> Bool {
        browserAddressBarFixPlanned && !PHTVAppDetectionService.skipsAddressBarPlaceholder(bundleId)
    }

    @objc(processSignalPlanForBundleId:keyCode:spaceKeyCode:slashKeyCode:extCode:backspaceCount:newCharCount:isBrowserApp:isSpotlightTarget:needsPrecomposedBatched:browserFixEnabled:)
    class func processSignalPlan(
        forBundleId bundleId: String?,
        keyCode: Int32,
        spaceKeyCode: Int32,
        slashKeyCode: Int32,
        extCode: Int32,
        backspaceCount: Int32,
        newCharCount: Int32,
        isBrowserApp: Bool,
        isSpotlightTarget: Bool,
        needsPrecomposedBatched: Bool,
        browserFixEnabled: Bool
    ) -> PHTVProcessSignalPlanBox {
        let compatibilityProfile = PHTVCompatibilityProfileResolver.resolve(forBundleId: bundleId)
        let isNotionApp = PHTVAppDetectionService.isNotionApp(bundleId)
        let inputStrategy = strategy(
            forSpaceKey: keyCode == spaceKeyCode,
            slashKey: keyCode == slashKeyCode,
            extCode: extCode,
            backspaceCount: backspaceCount,
            isBrowserApp: isBrowserApp,
            isSpotlightTarget: isSpotlightTarget,
            needsPrecomposedBatched: needsPrecomposedBatched,
            browserFixEnabled: browserFixEnabled,
            isNotionApp: isNotionApp,
            needsLegacySpaceCommitFix: compatibilityProfile.needsLegacySpaceCommitFix,
            usesHybridBrowserEditorFix: PHTVAppDetectionService.usesHybridBrowserEditorFix(bundleId)
        )

        return PHTVProcessSignalPlanBox(
            shouldBypassForFigma: shouldBypassSpaceForFigma(
                withBundleId: bundleId,
                keyCode: keyCode,
                backspaceCount: backspaceCount,
                newCharCount: newCharCount,
                spaceKeyCode: spaceKeyCode
            ),
            isNotionApp: isNotionApp,
            isSpecialApp: inputStrategy.isSpecialApp,
            isPotentialShortcut: inputStrategy.isPotentialShortcut,
            isBrowserFix: inputStrategy.isBrowserFix,
            shouldSkipSpace: inputStrategy.shouldSkipSpace,
            shouldTryBrowserAddressBarFix: inputStrategy.shouldTryBrowserAddressBarFix,
            shouldTryLegacyNonBrowserFix: inputStrategy.shouldTryLegacyNonBrowserFix,
            shouldLogSpaceSkip: inputStrategy.shouldLogSpaceSkip
        )
    }

    @objc(engineSignalActionForEngineCode:doNothingCode:willProcessCode:restoreCode:restoreAndStartNewSessionCode:replaceMacroCode:)
    class func engineSignalAction(
        forEngineCode code: Int32,
        doNothingCode: Int32,
        willProcessCode: Int32,
        restoreCode: Int32,
        restoreAndStartNewSessionCode: Int32,
        replaceMacroCode: Int32
    ) -> Int32 {
        if code == willProcessCode || code == restoreCode || code == restoreAndStartNewSessionCode {
            return PHTVEngineSignalAction.processSignal.rawValue
        }
        if code == replaceMacroCode {
            return PHTVEngineSignalAction.replaceMacro.rawValue
        }
        if code == doNothingCode {
            return PHTVEngineSignalAction.doNothing.rawValue
        }
        return PHTVEngineSignalAction.none.rawValue
    }
}
