//
//  PermissionGuidePanel.swift
//  PHTV
//
//  The small guide that stays beside System Settings.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import SwiftUI

/// Floats next to System Settings and never on top of its buttons or its
/// warning. Clicking it leaves System Settings in front.
@MainActor
final class PermissionGuidePanel {
    private let panel: NSPanel
    private let hosting: NSHostingView<PermissionGuidePanelView>
    /// Where the guide put the panel; elsewhere means the person moved it.
    private var placedOrigin: NSPoint?
    private var wasMovedByPerson = false

    init(controller: PermissionGuideController) {
        hosting = NSHostingView(rootView: PermissionGuidePanelView(controller: controller))
        hosting.sizingOptions = [.intrinsicContentSize]
        panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: hosting.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = L("Cấp quyền cho \(controller.appName)")
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = hosting
    }

    func show(beside settingsBounds: CGRect?) {
        placedOrigin = nil
        wasMovedByPerson = false
        follow(settingsBounds)
        if NSApp.isHidden {
            NSApp.unhideWithoutActivation()
        }
        panel.orderFrontRegardless()
    }

    func close() {
        panel.close()
    }

    /// Off the screen while the person is busy in another app.
    func setAside(_ isAside: Bool) {
        if isAside {
            if panel.isVisible { panel.orderOut(nil) }
        } else if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    /// Keeps the guide beside the window. `settingsBounds` has a top-left
    /// origin, as Core Graphics reports it.
    func follow(_ settingsBounds: CGRect?) {
        let size = hosting.fittingSize
        if panel.frame.size != size {
            // Grow downwards: the top edge stays where the eye is.
            panel.setFrame(
                NSRect(x: panel.frame.minX, y: panel.frame.maxY - size.height, width: size.width, height: size.height),
                display: true
            )
            if placedOrigin != nil, !wasMovedByPerson { placedOrigin = panel.frame.origin }
        }
        if let placedOrigin, placedOrigin != panel.frame.origin {
            wasMovedByPerson = true
        }
        guard !wasMovedByPerson else { return }

        let settingsFrame = settingsBounds.flatMap(Self.cocoaFrame)
        let screen = settingsFrame.flatMap { frame in
            NSScreen.screens.max { $0.frame.intersection(frame).area < $1.frame.intersection(frame).area }
        } ?? NSScreen.main
        guard let visibleFrame = screen?.visibleFrame else { return }
        let origin = Self.origin(panelSize: size, settingsFrame: settingsFrame, visibleFrame: visibleFrame)
        if origin != panel.frame.origin {
            panel.setFrameOrigin(origin)
        }
        placedOrigin = panel.frame.origin
    }

    /// Right of System Settings when it fits, otherwise left, otherwise over
    /// the side with more room, where the sidebar is. Top edges line up.
    static func origin(panelSize: NSSize, settingsFrame: NSRect?, visibleFrame: NSRect, gap: CGFloat = 12) -> NSPoint {
        let inset = visibleFrame.insetBy(dx: gap, dy: gap)
        guard let settingsFrame else {
            return NSPoint(x: inset.maxX - panelSize.width, y: inset.maxY - panelSize.height)
        }
        let rightRoom = inset.maxX - (settingsFrame.maxX + gap)
        let leftRoom = (settingsFrame.minX - gap) - inset.minX
        let x: CGFloat
        if rightRoom >= panelSize.width {
            x = settingsFrame.maxX + gap
        } else if leftRoom >= panelSize.width {
            x = settingsFrame.minX - gap - panelSize.width
        } else {
            // The sidebar has nothing to click here; the buttons are elsewhere.
            x = leftRoom >= rightRoom ? inset.minX : inset.maxX - panelSize.width
        }
        let y = min(max(settingsFrame.maxY - panelSize.height, inset.minY), inset.maxY - panelSize.height)
        return NSPoint(x: x, y: y)
    }

    private static func cocoaFrame(_ bounds: CGRect) -> NSRect? {
        // The first screen holds the origin of both coordinate systems.
        guard let primary = NSScreen.screens.first else { return nil }
        return NSRect(
            x: bounds.minX,
            y: primary.frame.maxY - bounds.maxY,
            width: bounds.width,
            height: bounds.height
        )
    }
}

private extension NSRect {
    var area: CGFloat { isNull ? 0 : width * height }
}

// MARK: - Content

struct PermissionGuidePanelView: View {
    let controller: PermissionGuideController
    /// A step someone looks up by hand; nil follows System Settings.
    @State private var chosenStep: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 340
    private static let padding: CGFloat = 14

    private var shownStep: Int { chosenStep ?? controller.currentStepIndex }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            switch controller.phase {
            case .ready:
                PermissionGuideReadyView(appName: controller.appName, settingsApp: controller.labels.settingsApp)
            case .starting:
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(L("Đã có quyền, đang bật bộ gõ…"))
                        .font(.system(size: 13, weight: .medium))
                }
                .padding(.vertical, 6)
            case .chosenAppsOnly:
                PermissionGuideChosenAppsView(controller: controller)
            case .guiding:
                if controller.isSettingsClosed {
                    reopenSettings
                } else {
                    guide
                }
            }
        }
        .padding(Self.padding)
        .frame(width: Self.width, alignment: .leading)
        .background(PermissionGuidePanelBackground())
        .phtvLanguageScoped()
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: shownStep)
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: controller.phase)
        .onChange(of: controller.currentStepIndex) { _, index in
            // System Settings moved on: so does the guide.
            chosenStep = nil
            AccessibilityNotification.Announcement(controller.steps[index].title).post()
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage ?? NSImage())
                .resizable()
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
            Text(L("Cấp quyền cho \(controller.appName)"))
                .font(.system(size: 13, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button(action: controller.close) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(Color.primary.opacity(0.08)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(L("Đóng hướng dẫn"))
            .accessibilityLabel(L("Đóng hướng dẫn"))
        }
    }

    private var guide: some View {
        let step = controller.steps[shownStep]
        return VStack(alignment: .leading, spacing: 12) {
            PermissionGuideScene(
                kind: step.kind,
                labels: controller.labels,
                appName: controller.appName,
                width: Self.width - 2 * Self.padding
            )
            .id(step.kind)
            .transition(.opacity)

            PermissionGuideStepText(number: shownStep + 1, step: step)

            if let reassurance = step.reassurance {
                Label {
                    Text(reassurance).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lock.shield.fill").foregroundStyle(.green)
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }

            if step.kind == .turnOn {
                PermissionGuideDraggableIcon(appName: controller.appName)
            }

            HStack(spacing: 6) {
                stepDots
                Spacer()
                pageButton("chevron.left", label: L("Bước trước"), to: shownStep - 1)
                pageButton("chevron.right", label: L("Bước sau"), to: shownStep + 1)
            }
        }
    }

    private var stepDots: some View {
        HStack(spacing: 5) {
            ForEach(controller.steps.indices, id: \.self) { index in
                Capsule()
                    .fill(index == shownStep ? Color.accentColor : Color.primary.opacity(index < shownStep ? 0.35 : 0.15))
                    .frame(width: index == shownStep ? 18 : 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(L("Bước \(shownStep + 1) trên \(controller.steps.count)"))
    }

    private func pageButton(_ symbol: String, label: String, to index: Int) -> some View {
        Button {
            chosenStep = index
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .frame(width: 24, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .disabled(!controller.steps.indices.contains(index))
        .opacity(controller.steps.indices.contains(index) ? 1 : 0.3)
        .help(label)
        .accessibilityLabel(label)
    }

    private var reopenSettings: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("\(controller.labels.settingsApp) đã đóng"))
                .font(.system(size: 15, weight: .semibold))
            Text(L("\(controller.appName) vẫn chưa có quyền. Mở lại để làm tiếp."))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            HStack {
                Button(L("Để sau"), action: controller.close)
                    .adaptiveBorderedButtonStyle()
                Spacer()
                Button(L("Mở lại")) { controller.start() }
                    .adaptiveProminentButtonStyle()
            }
        }
    }
}

// MARK: - Pieces shared with the setup

struct PermissionGuideStepText: View {
    let number: Int
    let step: PermissionGuideStep

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Text(verbatim: "\(number)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Circle().fill(Color.orange))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(step.title)
                    .font(.system(size: 14, weight: .semibold))
                Text(step.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct PermissionGuideReadyView: View {
    let appName: String
    let settingsApp: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 30))
                .foregroundStyle(.green)
                .symbolEffect(.bounce, value: true)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(L("\(appName) gõ được rồi"))
                    .font(.system(size: 15, weight: .semibold))
                Text(L("Bạn có thể đóng \(settingsApp)."))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// "Choose Apps" was picked: PHTV is in the list but types nowhere.
struct PermissionGuideChosenAppsView: View {
    let controller: PermissionGuideController
    var isWide = false

    var body: some View {
        PermissionGuideProblemView(
            icon: "exclamationmark.triangle.fill",
            tint: .orange,
            title: L("\(controller.appName) mới được phép trong vài ứng dụng"),
            text: L("Bộ gõ cần hoạt động trong mọi ứng dụng. Bấm ⓘ cạnh \(controller.appName), bật “\(controller.labels.allAppsSwitch)”, rồi bấm “\(controller.labels.confirmButton)” ở từng mục."),
            isWide: isWide
        ) {
            if controller.canReset {
                Button(L("Làm lại từ đầu")) { controller.resetAndStart() }
                    .adaptiveProminentButtonStyle()
                    .help(L("Xoá quyền hiện tại của \(controller.appName) rồi chỉ lại từ bước 1."))
            }
        }
    }
}

/// What went wrong, how to go on, and the button for it: below the words in
/// the guide, beside them in the wider setup.
struct PermissionGuideProblemView<Action: View>: View {
    let icon: String
    let tint: Color
    let title: String
    let text: String
    let isWide: Bool
    @ViewBuilder let action: Action

    var body: some View {
        if isWide {
            HStack(spacing: 18) {
                words
                Spacer(minLength: 0)
                action.fixedSize()
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                words
                HStack {
                    Spacer(minLength: 0)
                    action
                }
            }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: isWide ? 4 : 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The app's icon as a file, for lists that take apps by drag and drop.
private struct PermissionGuideDraggableIcon: View {
    let appName: String
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage ?? NSImage())
                .resizable()
                .frame(width: 40, height: 40)
                .scaleEffect(isHovering ? 1.06 : 1)
                .animation(.easeOut(duration: 0.15), value: isHovering)
                .onHover { isHovering = $0 }
                .onDrag { NSItemProvider(object: Bundle.main.bundleURL as NSURL) }
            Text(L("Kéo biểu tượng này vào danh sách nếu chưa thấy \(appName)."))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PHTVRoundedRect(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
        .accessibilityLabel(L("Biểu tượng \(appName), kéo vào danh sách quyền"))
    }
}

private struct PermissionGuidePanelBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = PHTVRoundedRect(cornerRadius: 20)
        if #available(macOS 26.0, *), !reduceTransparency {
            shape.fill(Color(nsColor: .windowBackgroundColor).opacity(0.55))
                .glassEffect(.regular, in: shape)
        } else {
            shape.fill(Color(nsColor: .windowBackgroundColor))
                .overlay(shape.stroke(Color.primary.opacity(0.12), lineWidth: 0.5))
        }
    }
}
