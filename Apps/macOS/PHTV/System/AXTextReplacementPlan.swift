import Foundation

/// A text edit is safe only when the target reports a valid UTF-16 selection.
struct AXTextReplacementPlan {
    let value: String
    let caret: Int
    let includesTrailingSelection: Bool
    /// The text the edit takes away.
    let removed: String

    /// False when the field has probably not shown the latest letters yet:
    /// what goes away should be what comes back, without its accents. Text
    /// that is put back as typed ("tét" to "test") looks the same way.
    func looksSettled(insertion: String) -> Bool {
        let before = Self.bare(removed)
        let after = Self.bare(insertion)
        return !before.isEmpty && (after.hasPrefix(before) || before.hasPrefix(after))
    }

    private static func bare(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "đ", with: "d")
    }

    static func make(value: String, selection: NSRange?, backspaceCount: Int, insertion: String) -> Self? {
        let source = value as NSString
        guard let selection,
              selection.location >= 0, selection.length >= 0,
              selection.location <= source.length,
              selection.length <= source.length - selection.location else { return nil }

        let trailing = selection.length > 0 && NSMaxRange(selection) == source.length
        let range: NSRange
        if selection.length > 0 && !trailing {
            range = selection
        } else {
            let start = PHTVAccessibilityService.calculateDeleteStartForAX(
                value, caretLocation: selection.location, backspaceCount: backspaceCount)
            range = NSRange(location: start, length: selection.location - start + selection.length)
        }
        let replacement = source.replacingCharacters(in: range, with: insertion)
        let removed = NSRange(location: range.location, length: max(0, selection.location - range.location))
        return Self(value: replacement, caret: range.location + (insertion as NSString).length,
                    includesTrailingSelection: trailing, removed: source.substring(with: removed))
    }
}
