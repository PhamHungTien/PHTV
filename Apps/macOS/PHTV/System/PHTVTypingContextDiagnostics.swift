//
//  PHTVTypingContextDiagnostics.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import os

/// How PHTV handled one correction: the app it typed into, the apps the other
/// signals named, and how the old letters were removed. Bundle ids and
/// decisions only, never what was typed.
struct PHTVTypingContextSample: Equatable {
    var effectiveBundleId: String?
    var eventTargetBundleId: String?
    var focusedBundleId: String?
    var frontmostBundleId: String?
    var isBrowser: Bool
    var spotlightActive: Bool
    var addressBar: Bool
    var fix: String

    var summary: String {
        func name(_ bundleId: String?) -> String { bundleId ?? "unknown" }
        var parts = ["typing in \(name(effectiveBundleId))"]
        if eventTargetBundleId != effectiveBundleId { parts.append("event app \(name(eventTargetBundleId))") }
        if focusedBundleId != effectiveBundleId { parts.append("focused \(name(focusedBundleId))") }
        if frontmostBundleId != effectiveBundleId { parts.append("front \(name(frontmostBundleId))") }
        parts.append(isBrowser ? "browser" : "app")
        if spotlightActive { parts.append("search field") }
        if addressBar { parts.append("address bar") }
        parts.append("fix: \(fix)")
        return parts.joined(separator: ", ")
    }
}

/// Keeps the last few distinct typing contexts for bug reports and logs each
/// change, so a report shows which app and correction path PHTV used.
final class PHTVTypingContextDiagnostics: Sendable {
    static let shared = PHTVTypingContextDiagnostics()
    static let historyLimit = 12

    private struct Entry: Sendable {
        let date: Date
        let text: String
    }

    private struct State: Sendable {
        var last: PHTVTypingContextSample?
        var history: [Entry] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// Records a correction. Returns its summary when it differs from the
    /// previous one, nil when nothing changed.
    @discardableResult
    func note(_ sample: PHTVTypingContextSample, at date: Date = Date()) -> String? {
        state.withLock { state in
            guard sample != state.last else { return nil }
            state.last = sample
            let text = sample.summary
            state.history.append(Entry(date: date, text: text))
            if state.history.count > Self.historyLimit {
                state.history.removeFirst(state.history.count - Self.historyLimit)
            }
            return text
        }
    }

    var lastSummary: String? {
        state.withLock { $0.history.last?.text }
    }

    func historyLines() -> [String] {
        let entries = state.withLock { $0.history }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return entries.map { "\(formatter.string(from: $0.date))  \($0.text)" }
    }

    /// Name of the correction path, as shown in reports.
    static func fixDescription(
        isSpotlight: Bool, preparation: PHTVInputStrategyService.Preparation, isAddressBar: Bool, isGoogleSheets: Bool,
        pacedDelayMs: Int = 0
    ) -> String {
        if isSpotlight { return "Accessibility" }
        let fix = switch preparation {
        case .placeholder: isAddressBar ? "placeholder (address bar)" : isGoogleSheets ? "placeholder (Google Sheets)" : "placeholder (app)"
        case .selectingLastLetter: "select + Backspace"
        case .none: "Backspace"
        }
        return pacedDelayMs > 0 ? "\(fix), \(pacedDelayMs) ms apart" : fix
    }

    static func noteCorrection(
        in target: PHTVKeyTarget, preparation: PHTVInputStrategyService.Preparation, isAddressBar: Bool, isGoogleSheets: Bool
    ) {
        let sample = PHTVTypingContextSample(
            effectiveBundleId: target.bundleId,
            eventTargetBundleId: target.eventBundleId,
            focusedBundleId: target.focusedBundleId,
            frontmostBundleId: PHTVAppContextService.currentFrontmostBundleId(),
            isBrowser: target.isBrowser,
            spotlightActive: target.spotlightActive,
            addressBar: isAddressBar,
            fix: fixDescription(
                isSpotlight: target.app.shouldPostToHIDTap, preparation: preparation, isAddressBar: isAddressBar,
                isGoogleSheets: isGoogleSheets, pacedDelayMs: PHTVAppDetectionService.pacedReplacementDelayMs(target.bundleId)))
        if let text = shared.note(sample) {
            PHTVPublicLog.runtime.notice("[Typing] \(text, privacy: .public)")
        }
    }
}
