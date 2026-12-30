//
//  PHTVVietnameseEngine+Capitals.swift
//  PHTV
//
//  Sentences begin with a capital.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

extension PHTVVietnameseEngine {
    /// The first letter of a sentence becomes a capital.
    func upperCaseFirstCharacter() {
        guard (typingWord[0] & CAPS_MASK) == 0 else { return }
        // A raw native Text Replacement prefix is already on screen when
        // its word gets capitalized one key later: keep the deletion the
        // engine planned for it (issue #240).
        if hCode != HookCodeState.willProcess.rawValue { hBPC = 0 }
        hCode = HookCodeState.willProcess.rawValue
        hNCC = 1
        typingWord[0] |= CAPS_MASK
        hData[0] = get(typingWord[0])
    }

    /// What a sign means for the next letter.
    func nextCapitals(after key: UInt16, _ capsStatus: UInt8, before: Capitals) -> Capitals {
        let isDot = key == KEY_DOT && capsStatus != 1
        if isDot, before.isInEllipsis || before.isNext && before.needsSpace { return Capitals(isInEllipsis: true) }
        if key == KEY_RETURN || key == KEY_ENTER { return Capitals(isNext: true) }
        // "?" and "!"
        if isDot || capsStatus == 1 && (key == KEY_SLASH || key == KEY_1) { return Capitals(isNext: true, needsSpace: true) }
        // Quotes and brackets around the first word.
        let isAround = key == KEY_QUOTE || isBracketKey(key) || capsStatus == 1 && (key == KEY_9 || key == KEY_0)
        return isAround ? Capitals(isNext: before.isNext, needsSpace: before.needsSpace) : Capitals()
    }
}
