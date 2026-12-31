//
//  SettingsSheet.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

/// A sheet over Settings: its name, what to fill in, and the two ways out.
struct SettingsSheet<Content: View>: View {
    let title: String
    let confirm: String
    var canConfirm = true
    /// Stands next to the buttons.
    var note: String?
    var width: CGFloat = 420
    let onConfirm: () -> Void
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            content
            HStack(spacing: 10) {
                if let note {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button(L("Hủy"), role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(confirm, action: onConfirm)
                    .adaptiveProminentButtonStyle()
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canConfirm)
            }
            .padding(.top, 4)
        }
        .textFieldStyle(.roundedBorder)
        .settingsTextField()
        .padding(20)
        .frame(width: width)
    }
}

/// Something to fill in. Its name stays above it while there is text in it.
struct SettingsField<Content: View>: View {
    private let name: String
    private let caption: String?
    private let content: Content

    init(_ name: String, caption: String? = nil, @ViewBuilder content: () -> Content) {
        self.name = name
        self.caption = caption
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            content
                .accessibilityLabel(name)
            if let caption {
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Room for more than one line, with an example while it is empty.
struct SettingsTextEditor: View {
    @Binding var text: String
    let placeholder: String
    var minHeight: CGFloat = 70

    var body: some View {
        TextEditor(text: $text)
            .font(.body)
            .scrollContentBackground(.hidden)
            .frame(minHeight: minHeight)
            .padding(4)
            .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(.primary.opacity(0.12), lineWidth: 1)
            }
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .allowsHitTesting(false)
                }
            }
    }
}
