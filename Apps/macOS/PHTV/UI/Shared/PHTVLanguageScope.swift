//
//  PHTVLanguageScope.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// Rebuilds the content when the interface language changes, so every L()
/// call in it runs again, and formats numbers and dates for that language.
/// State kept above this point survives the switch.
private struct PHTVLanguageScope: ViewModifier {
    func body(content: Content) -> some View {
        let language = PHTVLanguageModel.shared.language
        content
            .id(language)
            .environment(\.locale, language.locale)
    }
}

extension View {
    func phtvLanguageScoped() -> some View {
        modifier(PHTVLanguageScope())
    }
}
