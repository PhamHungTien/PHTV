//
//  PHTVEncodingDetector.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// Finds the encoding a Vietnamese text was written in: read in the right one
/// its words can be Vietnamese, read in any other they fall apart.
enum PHTVEncodingDetector {
    /// Enough to be sure, and quick for a whole book.
    private static let sampleLength = 4000

    /// nil if the text holds no Vietnamese mark that tells the encodings apart.
    static func encoding(of text: String) -> ConvertCodeTable? {
        let sample = String(text.prefix(sampleLength))
        // Only one encoding writes a letter and its mark as two characters.
        let hasCombiningMarks = sample.unicodeScalars.contains { (0x0300...0x036F).contains($0.value) }
        let scores = ConvertCodeTable.allCases.filter { ($0 == .unicodeCompound) == hasCombiningMarks }.map { table in
            (table: table, score: score(
                PHTVConvertToolTextConversionService.unicode(sample, fromCode: Int32(table.rawValue))))
        }
        guard let best = scores.max(by: { $0.score < $1.score }), best.score > 0 else { return nil }
        return best.table
    }

    /// Words with a mark count for the encoding if they can be Vietnamese, against it if not.
    private static func score(_ text: String) -> Int {
        text.lowercased().split { !$0.isLetter }.reduce(0) { score, word in
            guard word.contains(where: { !$0.isASCII }) else { return score }
            return score + (isVietnamese(String(word)) ? 1 : -1)
        }
    }

    private static let tones: [Unicode.Scalar: PHTVVietnameseSyllable.Tone] = [
        "\u{0301}": .acute, "\u{0300}": .grave, "\u{0309}": .hook, "\u{0303}": .tilde, "\u{0323}": .dot,
    ]

    private static func isVietnamese(_ word: String) -> Bool {
        var letters = String.UnicodeScalarView()
        var tone: PHTVVietnameseSyllable.Tone?
        for scalar in word.decomposedStringWithCanonicalMapping.unicodeScalars {
            guard let mark = tones[scalar] else {
                letters.append(scalar)
                continue
            }
            guard tone == nil else { return false }
            tone = mark
        }
        return PHTVVietnameseSyllable.isPossible(
            String(letters).precomposedStringWithCanonicalMapping, tone: tone ?? .level)
    }
}
