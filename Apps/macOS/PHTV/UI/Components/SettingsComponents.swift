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
    static let sectionSpacing: CGFloat = 16
    static let sectionHeaderSpacing: CGFloat = 8
    static let cardContentHorizontalPadding: CGFloat = 12
    static let cardContentVerticalPadding: CGFloat = 8
    static let cardCornerRadius: CGFloat = 12
    static let rowVerticalPadding: CGFloat = 7
    static let rowControlColumnWidth: CGFloat = 168
    static let toggleControlWidth: CGFloat = 54
    static let defaultPickerWidth: CGFloat = 168
    static let sidebarMinWidth: CGFloat = 200
    static let sidebarIdealWidth: CGFloat = 240
    static let sidebarMaxWidth: CGFloat = 300
    static let detailMinWidth: CGFloat = 500
    static let detailMinHeight: CGFloat = 500
    static let windowMinSize = CGSize(width: 780, height: 550)
    static let windowIdealSize = CGSize(width: 900, height: 620)
}

private struct SettingsContentMaxWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = SettingsLayout.contentMaxWidth
}

extension EnvironmentValues {
    var settingsContentMaxWidth: CGFloat {
        get { self[SettingsContentMaxWidthKey.self] }
        set { self[SettingsContentMaxWidthKey.self] = newValue }
    }
}

// MARK: - Settings Page

extension View {
    func settingsPageFrame(maxWidth: CGFloat = SettingsLayout.contentMaxWidth) -> some View {
        self
            .frame(maxWidth: maxWidth, alignment: .top)
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(SettingsLayout.contentPadding)
    }
}

// MARK: - Settings Card

struct SettingsCard<Content: View, Trailing: View>: View {
    @Environment(\.settingsContentMaxWidth) private var contentMaxWidth
    let title: String
    let subtitle: String?
    let displaysSubtitle: Bool
    let trailing: Trailing
    let content: Content

    init(
        title: String,
        subtitle: String? = nil,
        icon: String,
        displaysSubtitle: Bool = false,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        _ = icon
        self.title = title
        self.subtitle = subtitle
        self.displaysSubtitle = displaysSubtitle
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionHeaderSpacing) {
            cardHeader

            content
                .padding(.horizontal, SettingsLayout.cardContentHorizontalPadding)
                .padding(.vertical, SettingsLayout.cardContentVerticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .settingsCardSurface()
        }
        .frame(maxWidth: contentMaxWidth, alignment: .leading)
    }

    @ViewBuilder
    private var cardHeader: some View {
        if displaysSubtitle, let subtitle {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .layoutPriority(1)

                Spacer(minLength: 12)

                trailing
                    .padding(.top, 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 2)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 12)

                trailing
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 2)
        }
    }
}

private struct SettingsCardSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: SettingsLayout.cardCornerRadius)
                    .fill(Color.primary.opacity(0.035))
            }
    }
}

private extension View {
    func settingsCardSurface() -> some View {
        modifier(SettingsCardSurface())
    }
}

// MARK: - Settings Picker Row

struct SettingsPickerRow<SelectionValue: Hashable, PickerContent: View>: View {
    let title: String
    let subtitle: String?
    let selectedTitle: String?
    let controlWidth: CGFloat
    @Binding var selection: SelectionValue
    let pickerContent: PickerContent

    init(
        title: String,
        subtitle: String? = nil,
        selection: Binding<SelectionValue>,
        selectedTitle: String? = nil,
        controlWidth: CGFloat = SettingsLayout.defaultPickerWidth,
        @ViewBuilder content: () -> PickerContent
    ) {
        self.title = title
        self.subtitle = subtitle
        self.selectedTitle = selectedTitle
        self.controlWidth = controlWidth
        self._selection = selection
        self.pickerContent = content()
    }

    var body: some View {
        SettingsRowLayout {
            rowLabel
                .layoutPriority(1)

            Group {
                if let selectedTitle {
                    Menu {
                        Picker(title, selection: $selection) {
                            pickerContent
                        }
                        .pickerStyle(.inline)
                    } label: {
                        Text(selectedTitle)
                            .lineLimit(1)
                            .frame(width: max(1, controlWidth - 32), alignment: .leading)
                    }
                    .menuStyle(.button)
                    .accessibilityLabel(title)
                    .accessibilityValue(selectedTitle)
                } else {
                    Picker("", selection: $selection) {
                        pickerContent
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
            }
            .controlSize(.small)
            .frame(width: controlWidth)
            .frame(width: max(controlWidth, SettingsLayout.rowControlColumnWidth), alignment: .trailing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
        .accessibilityElement(children: .combine)
    }

    private var rowLabel: some View {
        Text(title)
            .font(.body)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Settings Toggle Row

struct SettingsToggleRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        SettingsRowLayout {
            rowLabel
                .layoutPriority(1)

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .fixedSize()
                .frame(width: SettingsLayout.toggleControlWidth, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
        .accessibilityElement(children: .combine)
    }

    private var rowLabel: some View {
        Text(title)
            .font(.body)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Settings Selection Row

struct SettingsSelectionRow: View {
    let title: String
    let subtitle: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .frame(width: 18, height: 18)
                    .padding(.top, 1)

                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .settingsControlButtonStyle(isProminent: isSelected)
        .controlSize(.small)
    }
}

// MARK: - Settings Divider

struct SettingsDivider: View {
    var leadingInset: CGFloat = 0

    var body: some View {
        Divider()
            .padding(.leading, leadingInset)
    }
}

// MARK: - Status Card

struct StatusCard: View {
    let runtimeHealth: PHTVTypingRuntimeHealthSnapshot

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: statusIcon)
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(statusColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(statusTitle)
                    .font(.headline)
                    .foregroundStyle(.primary)
            }

            Spacer(minLength: 12)

            if shouldShowPermissionButton {
                Button(permissionButtonTitle) {
                    AppDelegate.current()?.continuePermissionGuidanceIfNeeded(
                        forceOpenSystemSettings: true
                    )
                }
                .controlSize(.small)
                .adaptiveProminentButtonStyle()
                .tint(.orange)
            }
        }
        .padding(.horizontal, SettingsLayout.cardContentHorizontalPadding)
        .padding(.vertical, SettingsLayout.cardContentVerticalPadding)
        .settingsCardSurface()
        .frame(maxWidth: SettingsLayout.contentMaxWidth)
    }

    private var statusColor: Color {
        switch runtimeHealth.phase {
        case .ready:
            return .green
        case .accessibilityRequired:
            return .orange
        case .relaunchPending:
            return .blue
        case .waitingForEventTap:
            return .yellow
        }
    }

    private var statusIcon: String {
        switch runtimeHealth.phase {
        case .ready:
            return "checkmark.shield.fill"
        case .accessibilityRequired:
            return "exclamationmark.triangle.fill"
        case .relaunchPending:
            return "arrow.clockwise.circle.fill"
        case .waitingForEventTap:
            return "clock.badge.exclamationmark.fill"
        }
    }

    private var statusTitle: String {
        switch runtimeHealth.phase {
        case .ready:
            return L("Sẵn sàng")
        case .accessibilityRequired:
            return PHTVTypingPermission.grant() == .chosenAppsOnly
                ? L("PHTV mới được phép trong vài ứng dụng")
                : L("PHTV chưa có quyền gõ tiếng Việt")
        case .relaunchPending:
            return L("Đang tự khởi động lại")
        case .waitingForEventTap:
            return L("Đang hoàn tất khởi tạo")
        }
    }

    private var shouldShowPermissionButton: Bool {
        switch runtimeHealth.phase {
        case .ready, .relaunchPending:
            return false
        case .accessibilityRequired, .waitingForEventTap:
            return true
        }
    }

    private var permissionButtonTitle: String {
        if runtimeHealth.phase == .accessibilityRequired {
            return L("Cấp quyền…")
        }
        return L("Thử lại ngay")
    }
}

// MARK: - Restore Key Button

struct RestoreKeyButton: View {
    let key: RestoreKey
    @Binding var selection: RestoreKey
    let themeColor: Color

    private var isSelected: Bool { selection == key }

    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selection = key
            }
        }) {
            HStack(spacing: 4) {
                Text(key.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if key != .esc {
                    Text(shortDisplayName)
                        .font(.system(size: 11))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .settingsControlButtonStyle(isProminent: isSelected)
        .controlSize(.small)
        .tint(themeColor)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }

    private var shortDisplayName: String {
        switch key {
        case .esc: return "ESC"
        case .option: return "Option"
        case .control: return "Control"
        }
    }
}

// MARK: - Shared Hotkey Recorder Button & Label

struct SettingsShortcutRecorderLabel: View {
    let text: String
    let isRecording: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isRecording ? "keyboard.badge.ellipsis" : "keyboard")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isRecording ? Color.accentColor : .secondary)
                .frame(width: 16)

            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isRecording ? Color.accentColor : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 0)
        }
    }
}

struct SettingsShortcutRecorderButtonStyle: ButtonStyle {
    let isRecording: Bool
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 10)
            .frame(width: SettingsLayout.rowControlColumnWidth, height: 32, alignment: .leading)
            .background {
                PHTVRoundedRect(cornerRadius: 7)
                    .fill(backgroundColor)
                    .overlay {
                        PHTVRoundedRect(cornerRadius: 7)
                            .stroke(borderColor, lineWidth: isRecording ? 1.5 : 1)
                    }
            }
            .contentShape(PHTVRoundedRect(cornerRadius: 7))
            .opacity(configuration.isPressed ? 0.82 : 1)
    }

    private var backgroundColor: Color {
        if isRecording {
            return Color.accentColor.opacity(colorScheme == .dark ? 0.18 : 0.12)
        }
        return Color(NSColor.controlBackgroundColor)
    }

    private var borderColor: Color {
        if isRecording {
            return Color.accentColor.opacity(colorScheme == .dark ? 0.8 : 0.65)
        }
        return Color(NSColor.separatorColor).opacity(colorScheme == .dark ? 0.9 : 0.65)
    }
}

// MARK: - Unified Hotkey Capture Services

final class UnifiedHotkeyCaptureView: NSView {
    var onKeyPress: ((UInt16, NSEvent.ModifierFlags, UInt64) -> Void)?
    var onCancel: (() -> Void)?
    private var localMonitor: Any?
    private var maxModifiers: NSEvent.ModifierFlags = []
    private var maxRawFlags: UInt64 = 0
    private var keyDownHappened = false

    var isRecording = false {
        didSet {
            isRecording ? startRecording() : stopRecording()
        }
    }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if isRecording {
            focusForCapture()
        }
    }

    private func startRecording() {
        focusForCapture()
        guard localMonitor == nil else { return }
        maxModifiers = []
        maxRawFlags = 0
        keyDownHappened = false

        guard let monitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown], handler: { [weak self] event in
            guard let self, self.isRecording else { return event }

            if event.type == .flagsChanged {
                let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                let raw = UInt64(event.modifierFlags.rawValue)
                let keyCode = event.keyCode
                
                if !flags.isEmpty {
                    self.maxModifiers = self.maxModifiers.union(flags)
                    self.maxRawFlags |= raw
                } else if !self.maxModifiers.isEmpty && !self.keyDownHappened {
                    if self.maxModifiersMatchKey(keyCode: keyCode, maxMods: self.maxModifiers) {
                        self.capture(keyCode: keyCode, modifiers: [], rawFlags: self.maxRawFlags)
                    } else {
                        self.capture(keyCode: KeyCode.noKey, modifiers: self.maxModifiers, rawFlags: self.maxRawFlags)
                    }
                    return nil
                }
            } else if event.type == .keyDown {
                self.keyDownHappened = true
                let keyCode = event.keyCode
                let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                let raw = UInt64(event.modifierFlags.rawValue) | self.maxRawFlags
                
                if keyCode == KeyCode.escape && flags.isEmpty {
                    self.cancel()
                    return nil
                }
                
                self.capture(keyCode: keyCode, modifiers: flags, rawFlags: raw)
                return nil
            }

            return event
        }) else { return }
        localMonitor = monitor
    }

    fileprivate func stopRecording() {
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }

    private func focusForCapture() {
        window?.makeFirstResponder(self)
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isRecording else { return }
            self.window?.makeFirstResponder(self)
        }
    }

    private func capture(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, rawFlags: UInt64) {
        isRecording = false
        Task { @MainActor [weak self] in
            self?.onKeyPress?(keyCode, modifiers, rawFlags)
        }
    }

    private func cancel() {
        isRecording = false
        Task { @MainActor [weak self] in
            self?.onCancel?()
        }
    }

    private func maxModifiersMatchKey(keyCode: UInt16, maxMods: NSEvent.ModifierFlags) -> Bool {
        switch keyCode {
        case 58, 61: return maxMods == [.option]
        case 59, 62: return maxMods == [.control]
        case 56, 60: return maxMods == [.shift]
        case 55, 54: return maxMods == [.command]
        case 63: return maxMods == [.function]
        default: return false
        }
    }
}

struct UnifiedHotkeyEventHandler: NSViewRepresentable {
    @Binding var isRecording: Bool
    var onCaptured: (UInt16, NSEvent.ModifierFlags, UInt64) -> Void
    var onCancelled: () -> Void

    func makeNSView(context: Context) -> NSView {
        let view = UnifiedHotkeyCaptureView()
        view.onKeyPress = { keyCode, modifiers, rawFlags in
            onCaptured(keyCode, modifiers, rawFlags)
        }
        view.onCancel = {
            onCancelled()
        }
        context.coordinator.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let captureView = nsView as? UnifiedHotkeyCaptureView {
            captureView.isRecording = isRecording
        }
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        (nsView as? UnifiedHotkeyCaptureView)?.stopRecording()
        coordinator.view = nil
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    class Coordinator {
        var view: UnifiedHotkeyCaptureView?
    }
}
