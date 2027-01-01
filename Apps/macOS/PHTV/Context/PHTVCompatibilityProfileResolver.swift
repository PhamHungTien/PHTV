//
//  PHTVCompatibilityProfileResolver.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import os

/// What PHTV has to know about an app to type into it. Most of it follows from
/// the bundle id alone, the rest from what has the focus there.
struct PHTVCompatibilityProfile: Equatable, Sendable {
    let bundleId: String?
    fileprivate(set) var kind: PHTVActiveAppProfile

    let isBrowser: Bool
    let isTerminalApp: Bool
    let isIDEApp: Bool
    let isChatApp: Bool
    let isOfficeApp: Bool
    let isNotionApp: Bool
    let isVirtualMachineApp: Bool
    let isSafari: Bool

    /// Spotlight and what works like it, or a search field.
    fileprivate(set) var isSpotlightLike: Bool
    fileprivate(set) var isTerminalPanel = false
    /// What is typed goes to a program in a terminal.
    fileprivate(set) var isCliTarget: Bool
    fileprivate(set) var cliProfileCode: Int32?
    /// Its text is changed through Accessibility, and keys go in at the lowest
    /// level: the field drops those that a program sends.
    fileprivate(set) var shouldPostToHIDTap: Bool

    let needsPrecomposedBatched: Bool
    let needsStepByStep: Bool
    /// One Backspace deletes a letter together with its combining mark.
    let containsUnicodeCompound: Bool
    let needsLegacySpaceCommitFix: Bool
    /// Nothing here ever completes what is typed in a way that takes a
    /// Backspace: programs built like a browser, pictures and films, and PHTV
    /// itself.
    let showsNoSuggestions: Bool
    /// Completes what is typed also where other apps do not.
    let completesInTexts: Bool
    let needsStrictAddressBarDetection: Bool
    let usesHybridBrowserEditorFix: Bool
    let supportsNativeSystemTextReplacements: Bool
    /// Never wait for this app's Accessibility while a key is on its way.
    let prefersLowLatencyEventContext: Bool

    fileprivate init(bundleId: String?) {
        typealias App = PHTVAppDetectionService
        self.bundleId = bundleId
        isBrowser = App.isBrowserApp(bundleId)
        isTerminalApp = App.isTerminalApp(bundleId)
        isIDEApp = App.isIDEApp(bundleId) || PHTVEditorForks.contain(bundleId)
        isChatApp = App.isChatApp(bundleId)
        isOfficeApp = App.isOfficeApp(bundleId)
        isNotionApp = App.isNotionApp(bundleId)
        isVirtualMachineApp = App.isVirtualMachineApp(bundleId)
        isSafari = App.isSafariApp(bundleId)

        isSpotlightLike = App.isSpotlightLikeApp(bundleId)
        isCliTarget = isTerminalApp
        shouldPostToHIDTap = isSpotlightLike
        needsPrecomposedBatched = App.needsPrecomposedBatched(bundleId)
        needsStepByStep = App.needsStepByStep(bundleId)
        containsUnicodeCompound = App.containsUnicodeCompound(bundleId)
        needsLegacySpaceCommitFix = App.needsLegacySpaceCommitFix(bundleId)
        showsNoSuggestions = !isBrowser && !isNotionApp
            && (App.isChromiumApp(bundleId) || PHTVChromiumApps.contains(bundleId) || bundleId == Bundle.main.bundleIdentifier
                || App.prefersLowLatencyEventContext(bundleId) && !isVirtualMachineApp)
        completesInTexts = App.completesInTexts(bundleId)
        needsStrictAddressBarDetection = App.needsStrictAddressBarDetection(bundleId)
        usesHybridBrowserEditorFix = App.usesHybridBrowserEditorFix(bundleId)
        supportsNativeSystemTextReplacements = !isIDEApp && App.supportsNativeSystemTextReplacements(bundleId)
        prefersLowLatencyEventContext = App.prefersLowLatencyEventContext(bundleId)

        kind = .generic
        kind = resolvedKind
        cliProfileCode = resolvedCliProfileCode(isClaudeCodeSession: false)
    }

    private var resolvedKind: PHTVActiveAppProfile {
        if isSpotlightLike { return .spotlightLike }
        if isCliTarget { return .terminal }
        if isIDEApp { return .editorIDE }
        if isChatApp { return .chat }
        if isOfficeApp { return .office }
        if isBrowser { return .browser }
        return PHTVAppDetectionService.isSystemUIApp(bundleId) ? .systemUI : .generic
    }

    private func resolvedCliProfileCode(isClaudeCodeSession: Bool) -> Int32? {
        guard isCliTarget else { return nil }
        let code = PHTVCliProfileService.profileCode(forBundleId: bundleId, isClaudeCodeSession: isClaudeCodeSession)
        return code == 0 && isIDEApp ? PHTVCliProfileService.editorProfileCode : code
    }

    fileprivate func focused(onSearchField: Bool, onTerminal: Bool, isClaudeCodeSession: Bool) -> Self {
        var profile = self
        profile.isSpotlightLike = isSpotlightLike || onSearchField
        profile.isTerminalPanel = onTerminal
        // An editor is not a terminal: as one it would show Backspaces as its
        // own Insert and Delete. Only its terminal panel is.
        profile.isCliTarget = isTerminalApp || onTerminal
        profile.shouldPostToHIDTap = shouldPostToHIDTap || onSearchField && !isBrowser
        profile.kind = profile.resolvedKind
        profile.cliProfileCode = profile.resolvedCliProfileCode(isClaudeCodeSession: isClaudeCodeSession)
        return profile
    }
}

/// Looks an app up once and remembers it: every key asks.
enum PHTVCompatibilityProfileResolver {
    private static let known = OSAllocatedUnfairLock(initialState: [String: PHTVCompatibilityProfile]())

    static func resolve(forBundleId bundleId: String?) -> PHTVCompatibilityProfile {
        let name = bundleId ?? ""
        if let profile = known.withLock({ $0[name] }) { return profile }
        let profile = PHTVCompatibilityProfile(bundleId: bundleId)
        known.withLock { known in
            if known.count >= 200 { known.removeAll() }
            known[name] = profile
        }
        return profile
    }

    static func resolve(
        forBundleId bundleId: String?, spotlightActive: Bool, isTerminalPanel: Bool, isClaudeCodeSession: Bool
    ) -> PHTVCompatibilityProfile {
        let profile = resolve(forBundleId: bundleId)
        guard spotlightActive || isTerminalPanel || isClaudeCodeSession else { return profile }
        return profile.focused(onSearchField: spotlightActive, onTerminal: isTerminalPanel, isClaudeCodeSession: isClaudeCodeSession)
    }
}

/// New editors made from VS Code appear all the time. Each has its workbench
/// inside, with an editor and a terminal.
private enum PHTVEditorForks {
    static func contain(_ bundleId: String?) -> Bool {
        guard let bundleId, let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) else { return false }
        return FileManager.default.fileExists(atPath: app.appendingPathComponent("Contents/Resources/app/out/vs/workbench").path)
    }
}
