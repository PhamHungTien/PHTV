//
//  SettingsComponents.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI

enum SettingsLayout {
    static let contentMaxWidth: CGFloat = 680
    static let contentPadding: CGFloat = 16
    static let sectionSpacing: CGFloat = 20
    static let sectionHeaderSpacing: CGFloat = 7
    static let cardContentHorizontalPadding: CGFloat = 12
    static let cardContentVerticalPadding: CGFloat = 4
    static let cardCornerRadius: CGFloat = 12
    static let rowVerticalPadding: CGFloat = 8
    /// Menus and shortcut fields share one width, so they line up down a page.
    static let controlWidth: CGFloat = 168
    static let sidebarMinWidth: CGFloat = 200
    static let sidebarIdealWidth: CGFloat = 230
    static let sidebarMaxWidth: CGFloat = 300
    static let windowMinSize = CGSize(width: 780, height: 550)
    static let windowIdealSize = CGSize(width: 900, height: 640)
}

// MARK: - Card

/// Settings that belong together. The title may be left out when the page has
/// already said it.
struct SettingsCard<Content: View, Accessory: View>: View {
    private let title: String?
    private let caption: String?
    private let accessory: Accessory
    private let content: Content

    init(
        _ title: String? = nil,
        caption: String? = nil,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.caption = caption
        self.accessory = accessory()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionHeaderSpacing) {
            if let title {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        if let caption {
                            Text(caption)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .settingsName(title)

                    Spacer(minLength: 0)
                    accessory
                }
                .padding(.horizontal, SettingsLayout.cardContentHorizontalPadding)
            }

            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.horizontal, SettingsLayout.cardContentHorizontalPadding)
            .padding(.vertical, SettingsLayout.cardContentVerticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.primary.opacity(0.04), in: .rect(cornerRadius: SettingsLayout.cardCornerRadius))
        }
    }
}

// MARK: - Rows

/// The name of a setting. The line under it is only for what the name cannot
/// say: an example, or what the other choice does.
struct SettingsRowLabel: View {
    let title: String
    var caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if let caption {
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// One setting: its name on the left, its control on the right.
struct SettingsRow<Control: View>: View {
    let title: String
    var caption: String?
    @ViewBuilder let control: Control

    var body: some View {
        SettingsRowLayout {
            SettingsRowLabel(title: title, caption: caption)
            HStack(spacing: 8) { control }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
        .settingsName(title)
    }
}

struct SettingsToggleRow: View {
    let title: String
    var caption: String?
    @Binding var isOn: Bool

    var body: some View {
        SettingsRow(title: title, caption: caption) {
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A menu of choices. A Picker is only as wide as its longest choice, so two
/// of them never line up; the button of a Menu can be given a width.
struct SettingsPickerRow<Value: Hashable, Choices: View, Footer: View>: View {
    private let title: String
    private let caption: String?
    private let selectedTitle: String
    @Binding private var selection: Value
    private let choices: Choices
    private let footer: Footer

    /// `footer` is for what comes after the choices in the menu.
    init(
        title: String,
        caption: String? = nil,
        selectedTitle: String,
        selection: Binding<Value>,
        @ViewBuilder choices: () -> Choices,
        @ViewBuilder footer: () -> Footer = { EmptyView() }
    ) {
        self.title = title
        self.caption = caption
        self.selectedTitle = selectedTitle
        self._selection = selection
        self.choices = choices()
        self.footer = footer()
    }

    var body: some View {
        SettingsRow(title: title, caption: caption) {
            Menu {
                Picker(title, selection: $selection) { choices }
                    .pickerStyle(.inline)
                    .labelsHidden()
                footer
            } label: {
                Text(selectedTitle)
                    .lineLimit(1)
                    .frame(minWidth: SettingsLayout.controlWidth - 32, alignment: .leading)
            }
            .menuStyle(.button)
            .controlSize(.small)
            .fixedSize()
            .accessibilityLabel(title)
            .accessibilityValue(selectedTitle)
        }
    }
}

/// Two or three choices that fit next to each other.
struct SettingsSegmentedRow<Value: Hashable, Choices: View>: View {
    let title: String
    var caption: String?
    @Binding var selection: Value
    @ViewBuilder let choices: Choices

    var body: some View {
        SettingsRow(title: title, caption: caption) {
            Picker(title, selection: $selection) { choices }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
        }
    }
}

struct SettingsSliderRow: View {
    let title: String
    var caption: String?
    let range: ClosedRange<Double>
    var step: Double = 0
    @Binding var value: Double
    let valueText: (Double) -> String
    var onEditingChanged: ((Bool) -> Void)?

    var body: some View {
        SettingsRow(title: title, caption: caption) {
            ContinuousSettingsSlider(value: $value, range: range, step: step, onEditingChanged: onEditingChanged)
                .controlSize(.small)
                .frame(width: 120)
                .accessibilityLabel(title)
            Text(valueText(value))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .frame(width: 40, alignment: .trailing)
        }
    }
}

/// Something to do now rather than a choice to keep.
struct SettingsActionRow: View {
    let title: String
    var caption: String?
    let button: String
    /// Red, for what cannot be taken back. The question that follows has the
    /// destructive button, this one only leads to it.
    var isDestructive = false
    var isBusy = false
    let action: () -> Void

    var body: some View {
        SettingsRow(title: title, caption: caption) {
            if isBusy {
                ProgressView().controlSize(.small)
            }
            Button(action: action) {
                Text(button)
                    .foregroundStyle(isDestructive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
            }
            .buttonStyle(.bordered)
            .disabled(isBusy)
            .accessibilityLabel("\(title), \(button)")
        }
    }
}

/// Leads to the page where this is set; the value says how it stands now.
struct SettingsLinkRow: View {
    let title: String
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SettingsRow(title: title) {
                Text(value)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

struct SettingsDivider: View {
    var body: some View { Divider() }
}

/// A choice that gets in the way of another one.
struct SettingsWarning: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.subheadline)
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, SettingsLayout.rowVerticalPadding)
    }
}

// MARK: - Permission

/// What keeps PHTV from typing, with the step that ends it.
struct StatusCard: View {
    let runtimeHealth: PHTVTypingRuntimeHealthSnapshot

    var body: some View {
        SettingsCard {
            SettingsRowLayout {
                Label {
                    Text(title).font(.headline)
                } icon: {
                    Image(systemName: icon)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(color)
                }
                .fixedSize(horizontal: false, vertical: true)

                HStack {
                    if let button {
                        Button(button) {
                            AppDelegate.current()?.continuePermissionGuidanceIfNeeded(forceOpenSystemSettings: true)
                        }
                        .adaptiveProminentButtonStyle()
                        .tint(.orange)
                    }
                }
            }
            .padding(.vertical, SettingsLayout.rowVerticalPadding)
        }
    }

    private var color: Color {
        switch runtimeHealth.phase {
        case .ready: .green
        case .accessibilityRequired: .orange
        case .relaunchPending: .blue
        case .waitingForEventTap: .yellow
        }
    }

    private var icon: String {
        switch runtimeHealth.phase {
        case .ready: "checkmark.shield.fill"
        case .accessibilityRequired: "exclamationmark.triangle.fill"
        case .relaunchPending: "arrow.clockwise.circle.fill"
        case .waitingForEventTap: "clock.badge.exclamationmark.fill"
        }
    }

    private var title: String {
        switch runtimeHealth.phase {
        case .ready:
            L("Sẵn sàng")
        case .accessibilityRequired:
            PHTVTypingPermission.grant() == .chosenAppsOnly
                ? L("PHTV mới được phép trong vài ứng dụng")
                : L("PHTV chưa có quyền gõ tiếng Việt")
        case .relaunchPending:
            L("Đang tự khởi động lại")
        case .waitingForEventTap:
            L("Đang hoàn tất khởi tạo")
        }
    }

    private var button: String? {
        switch runtimeHealth.phase {
        case .ready, .relaunchPending: nil
        case .accessibilityRequired: L("Cấp quyền…")
        case .waitingForEventTap: L("Thử lại ngay")
        }
    }
}
