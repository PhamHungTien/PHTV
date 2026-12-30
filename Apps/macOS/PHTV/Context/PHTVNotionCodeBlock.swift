//
//  PHTVNotionCodeBlock.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// Decides whether the focused element is a Notion code block.
///
/// The Notion code-block fix swaps in a very different output strategy (AX
/// select + type-over instead of backspaces). Applying it anywhere else
/// corrupts typing, so a stale `true` must never survive a context change —
/// it leaked into Outlook and swallowed the diacritics of every word.
enum PHTVNotionCodeBlockPolicy {
    /// Age below which a cached answer may still stand in for a transient
    /// accessibility failure *inside* Notion.
    static let staleFallbackMs: UInt64 = 500

    /// - Parameters:
    ///   - inNotionContext: whether the focused app is Notion (or a browser on Notion).
    ///   - axDetected: accessibility verdict, or `nil` when it could not be read.
    ///   - cachedResult: previous answer.
    ///   - cacheAgeMs: age of `cachedResult`, or `nil` when there is no cache.
    static func resolve(
        inNotionContext: Bool,
        axDetected: Bool?,
        cachedResult: Bool,
        cacheAgeMs: UInt64?
    ) -> Bool {
        // Never carry a code-block verdict outside Notion.
        guard inNotionContext else { return false }

        if let axDetected {
            return axDetected
        }

        // Still inside Notion but accessibility failed to answer: keep the last
        // known verdict briefly rather than flip-flopping mid-word.
        if let cacheAgeMs, cacheAgeMs < staleFallbackMs {
            return cachedResult
        }

        return false
    }
}

/// Pure evidence classifier shared by the native and browser AX paths. Firefox
/// exposes DOM identifiers and attributed fonts differently from Chromium, so
/// relying on a generic substring search for "code" misses real code blocks and
/// can also match unrelated names such as "Visual Studio Code".
enum PHTVNotionCodeBlockEvidence {
    private static let notionHosts = ["notion.so", "notion.site", "notion.com"]
    private static let codeCompanionTokens: Set<String> = [
        "block", "editor", "language", "source", "copy", "snippet", "pre"
    ]
    private static let monospacedFontMarkers = [
        "mono", "menlo", "monaco", "courier", "consolas",
        "sourcecode", "firacode", "iawriter"
    ]

    static func isNotionWorkspaceURL(_ value: String?) -> Bool {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return false
        }

        // Firefox may expose AXDocument as a schemeless host/path while its
        // AXURL value is a full URL. Normalize both forms before validating the
        // host, and never accept a mere substring such as notion.so.evil.test.
        let candidate = value.contains("://") ? value : "https://\(value)"
        guard let host = URLComponents(string: candidate)?.host?.lowercased() else {
            return false
        }

        return notionHosts.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    static func attributeIndicatesCodeBlock(_ value: String?) -> Bool {
        guard let value, !value.isEmpty else { return false }
        let tokens = value
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }

        guard !tokens.isEmpty else { return false }
        if tokens.contains("codeblock") || tokens.contains("sourcecode") {
            return true
        }
        guard tokens.contains("code") else { return false }
        return tokens.count == 1 || tokens.contains(where: codeCompanionTokens.contains)
    }

    static func fontIndicatesCodeBlock(name: String?, family: String?) -> Bool {
        [name, family]
            .compactMap { $0?.lowercased().filter(\.isLetter) }
            .contains { normalized in
                monospacedFontMarkers.contains { normalized.contains($0) }
            }
    }
}
