//
//  ViewModifiers.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

// MARK: - Shape

struct PHTVRoundedRect: InsettableShape {
    var cornerRadius: CGFloat
    var style: RoundedCornerStyle = .continuous
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> PHTVRoundedRect {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        // Not a ConcentricRectangle: inside a rounded container its corners turn square.
        RoundedRectangle(cornerRadius: max(0, cornerRadius - insetAmount), style: style)
            .path(in: rect.insetBy(dx: insetAmount, dy: insetAmount))
    }
}

// MARK: - Buttons

extension View {
    /// The button to press next: glass from macOS 26 on.
    @ViewBuilder
    func adaptiveProminentButtonStyle() -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    func adaptiveBorderedButtonStyle() -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
    }
}

struct GlassCloseButton: View {
    let action: () -> Void
    var size: CGFloat = 28
    var iconSize: CGFloat = 11

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: iconSize, weight: .semibold))
                .frame(width: max(size - 16, 12), height: max(size - 16, 12))
        }
        .adaptiveBorderedButtonStyle()
        .buttonBorderShape(.circle)
        .controlSize(.regular)
        .accessibilityLabel(L("Đóng"))
    }
}

// MARK: - Text

extension View {
    /// Names, keys and addresses are written as they are typed.
    func settingsTextField() -> some View {
        autocorrectionDisabled()
    }

    func roundedTextArea() -> some View {
        padding(6)
            .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 8))
    }
}

// MARK: - Settings window

extension View {
    @ViewBuilder
    func settingsBackground() -> some View {
        if #available(macOS 26.0, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }

    /// In the toolbar, so that it stays where it is when the sidebar is hidden.
    func conditionalSearchable(text: Binding<String>, prompt: String) -> some View {
        searchable(text: text, placement: .toolbar, prompt: prompt)
    }

    @ViewBuilder
    func settingsSearchToolbarBehavior() -> some View {
        if #available(macOS 26.0, *) {
            searchToolbarBehavior(.automatic)
        } else {
            self
        }
    }
}
