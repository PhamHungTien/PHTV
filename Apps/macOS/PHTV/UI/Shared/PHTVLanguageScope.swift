//
//  PHTVLanguageScope.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// Rebuilds the content when the interface language changes, so every L()
/// call in it runs again. State kept above this point survives the switch.
private struct PHTVLanguageScope: ViewModifier {
    func body(content: Content) -> some View {
        content.id(PHTVLanguageModel.shared.language)
    }
}

extension View {
    func phtvLanguageScoped() -> some View {
        modifier(PHTVLanguageScope())
    }
}

/// Compact language menu for places a newcomer sees first.
struct PHTVLanguageMenu: View {
    var body: some View {
        let current = PHTVLanguageModel.shared.language
        Menu {
            ForEach(PHTVInterfaceLanguage.allCases) { language in
                Button {
                    PHTVLanguageModel.shared.select(language)
                } label: {
                    if language == current {
                        Label(language.nativeName, systemImage: "checkmark")
                    } else {
                        Text(language.nativeName)
                    }
                }
            }
        } label: {
            Label(current.nativeName, systemImage: "globe")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("Ngôn ngữ · Language")
        .accessibilityLabel("Ngôn ngữ · Language")
    }
}
