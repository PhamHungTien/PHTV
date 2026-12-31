//
//  PHTVConvertToolHTML.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// The formatted copy of a text, as the clipboard holds it, with its text told apart from its tags.
struct PHTVConvertToolHTML {
    enum Part {
        case text
        case tag
        /// A character written as a name, like `&nbsp;`.
        case symbol
        /// A tag that starts a new line.
        case lineBreak
    }

    let text: String
    /// What each UTF-16 unit of `text` is.
    let parts: [Part]

    init(_ html: String, replacesOldFonts: Bool) {
        let html = NSMutableString(string: html)
        if replacesOldFonts {
            for match in Self.markup.matches(in: html as String, range: NSRange(location: 0, length: html.length)).reversed() {
                Self.replaceOldFonts(in: html, range: match.range)
            }
        }
        text = html as String

        var parts = [Part](repeating: .text, count: html.length)
        for match in Self.markup.matches(in: text, range: NSRange(location: 0, length: html.length)) {
            let name = match.range(at: 2)
            let isSymbol = html.character(at: match.range.location) == 38 // &
            for index in match.range.location..<match.range.upperBound {
                parts[index] = .tag
            }
            if isSymbol {
                parts[match.range.upperBound - 1] = .symbol
            } else if name.location != NSNotFound, Self.lineTags.contains(html.substring(with: name).lowercased()) {
                parts[match.range.upperBound - 1] = .lineBreak
            }
        }
        self.parts = parts
    }

    private static let lineTags: Set<String> = [
        "p", "div", "br", "hr", "li", "ul", "ol", "dl", "dt", "dd", "table", "tr", "td", "th",
        "h1", "h2", "h3", "h4", "h5", "h6", "blockquote", "pre", "section", "article", "header", "footer",
    ]

    /// Comments, styles and scripts with all they hold, tags (their name is group 2), named characters.
    private static let markup = regex(#"""
        <!--.*?-->|<(style|script|title)\b.*?</\1\s*>|</?([a-z][a-z0-9]*)(?:"[^"]*"|'[^']*'|[^'">]++)*+>|<[!?][^>]*>|&#?[a-z0-9]+;
        """#)

    /// Fonts made for an old encoding would show the converted text wrongly.
    private static func replaceOldFonts(in html: NSMutableString, range: NSRange) {
        let length = html.length
        times.replaceMatches(in: html, range: range, withTemplate: "Times New Roman")
        let rest = NSRange(location: range.location, length: range.length + html.length - length)
        others.replaceMatches(in: html, range: rest, withTemplate: "Arial")
    }

    private static let times = regex(#"(?:\.Vn|VNI-)Time\w*"#)
    private static let others = regex(#"(?:\.Vn|VNI-)\w+"#)

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // The patterns are written above, so this cannot fail.
        try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators])
    }
}
