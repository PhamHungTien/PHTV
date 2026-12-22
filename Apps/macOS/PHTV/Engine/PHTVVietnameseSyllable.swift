//
//  PHTVVietnameseSyllable.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// How a Vietnamese syllable can be spelled: an initial consonant, a rime and
/// a tone. A word that breaks these rules was meant in another language.
enum PHTVVietnameseSyllable {
    private static func set(_ list: String) -> Set<String> {
        Set(list.split(whereSeparator: \.isWhitespace).map(String.init))
    }

    static let onsets = set("b c ch d đ g gh gi h k kh l m n ng ngh nh p ph qu r s t th tr v x")

    static let rimes = set("""
        a ac ach ai am an ang anh ao ap at au ay ăc ăm ăn ăng ăp ăt âc âm ân âng âp ât âu ây
        e ec em en eng eo ep et ê êch êm ên ênh êp êt êu
        i ia ich iêc iêm iên iêng iêp iêt iêu im in inh ip it iu
        o oa oac oach oai oam oan oang oanh oao oap oat oay oăc oăm oăn oăng oăt oc oe oem oen oeo oet
        oi om on ong ooc oong op ot ô ôc ôi ôm ôn ông ôp ôt ơ ơi ơm ơn ơp ơt
        u ua uân uâng uât uây uc uê uêch uên uênh uêu ui um un ung uôc uôi uôm uôn uông uôt up ut
        uơ uy uya uych uyên uyêt uyn uynh uyp uyt uyu
        ư ưa ưc ưi ưm ưn ưng ươc ươi ươm ươn ương ươp ươt ươu ưt ưu y yêm yên yêng yêt yêu
        """)

    /// The rimes as they are typed before any mark: "ương" is "uong".
    static let bareRimes = Set(rimes.map(withoutMarks))

    private static func withoutMarks(_ text: String) -> String {
        let bare: [Character: Character] = ["ă": "a", "â": "a", "ê": "e", "ô": "o", "ơ": "o", "ư": "u"]
        return String(text.map { bare[$0] ?? $0 })
    }

    enum Tone {
        case level, acute, grave, hook, tilde, dot
    }

    /// - Parameter letters: the word in lower case, with its hats, hooks and
    ///   "đ" but without its tone.
    static func isPossible(_ letters: String, tone: Tone, extraOnsets: Set<String> = []) -> Bool {
        (0...min(3, letters.count)).contains { length in
            let onset = String(letters.prefix(length)), rime = String(letters.dropFirst(length))
            return (onset.isEmpty || onsets.contains(onset) || extraOnsets.contains(onset))
                && rimes.contains(rime)
                && goesTogether(onset, rime)
                && allows(tone, rime)
        }
    }

    /// "c", "g" and "ng" are written "k", "gh" and "ngh" before e, ê, i and y.
    private static func goesTogether(_ onset: String, _ rime: String) -> Bool {
        guard let vowel = rime.first else { return false }
        switch onset {
        case "c", "ng": return !"eêiy".contains(vowel)
        case "g": return !"eêy".contains(vowel)
        case "gh", "ngh": return "eêi".contains(vowel)
        case "qu": return !"uư".contains(vowel)
        default: return true
        }
    }

    /// A syllable that ends in c, ch, p or t takes only two tones: "tét",
    /// "tẹt". One without a tone, or with another one, is not Vietnamese.
    private static func allows(_ tone: Tone, _ rime: String) -> Bool {
        guard rime.hasSuffix("c") || rime.hasSuffix("ch") || rime.hasSuffix("p") || rime.hasSuffix("t") else { return true }
        return tone == .acute || tone == .dot
    }
}
