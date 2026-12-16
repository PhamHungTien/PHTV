//
//  PHTVTypingContextDiagnostics.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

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
final class PHTVTypingContextDiagnostics: @unchecked Sendable {
    static let shared = PHTVTypingContextDiagnostics()
    static let historyLimit = 12

    private let lock = NSLock()
    private var last: PHTVTypingContextSample?
    private var history: [(date: Date, text: String)] = []

    /// Records a correction. Returns its summary when it differs from the
    /// previous one, nil when nothing changed.
    @discardableResult
    func note(_ sample: PHTVTypingContextSample, at date: Date = Date()) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard sample != last else { return nil }
        last = sample
        let text = sample.summary
        history.append((date, text))
        if history.count > Self.historyLimit {
            history.removeFirst(history.count - Self.historyLimit)
        }
        return text
    }

    var lastSummary: String? {
        lock.lock()
        defer { lock.unlock() }
        return history.last?.text
    }

    func historyLines() -> [String] {
        lock.lock()
        let entries = history
        lock.unlock()
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return entries.map { "\(formatter.string(from: $0.date))  \($0.text)" }
    }

    /// Name of the correction path, as shown in reports.
    static func fixDescription(spotlightTarget: Bool,
                               adjustmentAction: Int32,
                               addressBar: Bool,
                               googleSheets: Bool) -> String {
        if spotlightTarget {
            return "Accessibility"
        }
        switch adjustmentAction {
        case PHTVBackspaceAdjustmentAction.sendEmptyCharacter.rawValue:
            if addressBar { return "placeholder (address bar)" }
            if googleSheets { return "placeholder (Google Sheets)" }
            return "placeholder (app)"
        case PHTVBackspaceAdjustmentAction.sendShiftLeftThenBackspace.rawValue:
            return "select + Backspace"
        default:
            return "Backspace"
        }
    }

    static func noteCorrection(targetContext: PHTVEventTargetContextBox,
                               spotlightTarget: Bool,
                               addressBar: Bool,
                               googleSheets: Bool,
                               adjustmentAction: Int32) {
        let sample = PHTVTypingContextSample(
            effectiveBundleId: targetContext.effectiveBundleId,
            eventTargetBundleId: targetContext.eventTargetBundleId,
            focusedBundleId: targetContext.focusedBundleId,
            frontmostBundleId: PHTVAppContextService.currentFrontmostBundleId(),
            isBrowser: targetContext.isBrowser,
            spotlightActive: targetContext.spotlightActive,
            addressBar: addressBar,
            fix: fixDescription(spotlightTarget: spotlightTarget,
                                adjustmentAction: adjustmentAction,
                                addressBar: addressBar,
                                googleSheets: googleSheets))
        if let text = shared.note(sample) {
            PHTVPublicLog.runtime.notice("[Typing] \(text, privacy: .public)")
        }
    }
}
