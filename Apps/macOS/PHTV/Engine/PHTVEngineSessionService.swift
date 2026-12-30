//
//  PHTVEngineSessionService.swift
//  PHTV
//
//  Engine initialization and session management.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

enum PHTVEngineSessionService {
    static func boot() {
        PHTVCoreSettingsBootstrapService.loadFromUserDefaults()
        PHTVLayoutCompatibilityService.autoEnableIfNeeded()
        PHTVKeyEventSenderService.initializeEventSource()
        engineInitialize()
        PHTVEngineStartupDataService.loadFromUserDefaults()
    }

    static func requestNewSession() {
        requestNewSessionInternal(allowUppercasePrime: true)
    }

    /// The cursor may be somewhere else now: forget the word that was typed,
    /// together with everything known about the place it was typed in.
    /// - Parameters:
    ///   - allowUppercasePrime: look whether a sentence begins there.
    ///   - preserveModifierState: a key that is down now was pressed before, and
    ///     its release is still to come.
    static func requestNewSessionInternal(allowUppercasePrime: Bool, preserveModifierState: Bool = false) {
        PHTVFocusedPlace.forget()
        engineResetInputSession()
        PHTVKeyEventSenderService.forgetLetterLengths()

        // Only the engine is told here, and it types Vietnamese.
        let beginsSentence = allowUppercasePrime && PHTVEngineRuntimeFacade.settings.capitalizesVietnamese
            && !PHTVAppDetectionService.prefersLowLatencyEventContext(PHTVAppContextService.currentFrontmostBundleId())
            && PHTVFocusedText.beginsSentence()
        if beginsSentence { enginePrimeUpperCaseFirstChar() }
        PHTVModifierRuntimeStateService.startNewSession(
            pendingUppercasePrimeCheck: !beginsSentence, keepsModifiers: preserveModifierState)
    }
}
