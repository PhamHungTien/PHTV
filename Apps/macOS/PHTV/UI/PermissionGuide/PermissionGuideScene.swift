//
//  PermissionGuideScene.swift
//  PHTV
//
//  Small drawings of what System Settings shows at each step, with a pointer
//  going where the person has to click.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import SwiftUI

/// One moment of a drawing: where the pointer is and whether it clicks.
struct PermissionGuideBeat: Equatable {
    var target: String
    var isPressed = false
    /// People touch the fingerprint sensor; they don't click it.
    var showsPointer = true
    var seconds: Double
}

struct PermissionGuideScene: View {
    static let designSize = CGSize(width: 320, height: 214)

    let kind: PermissionGuideStep.Kind
    let labels: PHTVSystemSettingsLabels
    let appName: String
    var width: CGFloat = designSize.width
    /// Shows one moment without moving. Also what Reduce Motion gets.
    var stillBeat: Int?

    var body: some View {
        let scale = width / Self.designSize.width
        PermissionGuideBeatLoop(beats: Self.beats(for: kind), stillBeat: stillBeat, restingBeat: Self.restingBeat(for: kind)) { index in
            drawing(at: index)
                .frame(width: Self.designSize.width, height: Self.designSize.height)
                .overlayPreferenceValue(PermissionGuideTargets.self) { targets in
                    PermissionGuidePointer(beat: Self.beats(for: kind)[index], targets: targets)
                }
        }
        .background(PermissionGuideBackdrop())
        .clipShape(PHTVRoundedRect(cornerRadius: 12))
        .overlay(PHTVRoundedRect(cornerRadius: 12).stroke(Color.primary.opacity(0.1), lineWidth: 0.5))
        .scaleEffect(scale, anchor: .topLeading)
        .frame(width: width, height: Self.designSize.height * scale, alignment: .topLeading)
        .allowsHitTesting(false)
        // The words beside the drawing say the same.
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func drawing(at index: Int) -> some View {
        switch kind {
        case .addApp:
            AddAppDrawing(labels: labels, appName: appName, isMenuOpen: index >= 2, isAppHighlighted: index >= 3)
        case .pickApp:
            PickAppDrawing(labels: labels, appName: appName, isAppSelected: index >= 1)
        case .chooseOverride:
            ChooseOverrideDrawing(labels: labels, appName: appName)
        case .confirmItems:
            ConfirmItemsDrawing(labels: labels, appName: appName, confirmedCount: min(index, labels.reviewItems.count))
        case .turnOn:
            TurnOnDrawing(labels: labels, appName: appName, isOn: index >= 2)
        case .authenticate:
            AuthenticateDrawing(isDone: index >= 1)
        }
    }

    static func beats(for kind: PermissionGuideStep.Kind) -> [PermissionGuideBeat] {
        switch kind {
        case .addApp:
            return [
                PermissionGuideBeat(target: "plus", seconds: 1.0),
                PermissionGuideBeat(target: "plus", isPressed: true, seconds: 0.35),
                PermissionGuideBeat(target: "app", seconds: 0.9),
                PermissionGuideBeat(target: "app", seconds: 0.7),
                PermissionGuideBeat(target: "app", isPressed: true, seconds: 1.1),
            ]
        case .pickApp:
            return [
                PermissionGuideBeat(target: "app", seconds: 1.1),
                PermissionGuideBeat(target: "app", isPressed: true, seconds: 0.6),
                PermissionGuideBeat(target: "open", seconds: 0.9),
                PermissionGuideBeat(target: "open", isPressed: true, seconds: 1.1),
            ]
        case .chooseOverride:
            return [
                PermissionGuideBeat(target: "override", seconds: 1.6),
                PermissionGuideBeat(target: "override", isPressed: true, seconds: 0.9),
            ]
        case .confirmItems:
            return (0..<5).map { PermissionGuideBeat(target: "item\($0)", isPressed: $0 > 0, seconds: 0.55) }
                + [
                    PermissionGuideBeat(target: "allow", seconds: 1.0),
                    PermissionGuideBeat(target: "allow", isPressed: true, seconds: 1.1),
                ]
        case .turnOn:
            return [
                PermissionGuideBeat(target: "switch", seconds: 1.1),
                PermissionGuideBeat(target: "switch", isPressed: true, seconds: 0.3),
                PermissionGuideBeat(target: "switch", seconds: 1.4),
            ]
        case .authenticate:
            return [
                PermissionGuideBeat(target: "touch", showsPointer: false, seconds: 1.6),
                PermissionGuideBeat(target: "touch", isPressed: true, showsPointer: false, seconds: 1.4),
            ]
        }
    }

    /// The moment that explains the step best on its own.
    static func restingBeat(for kind: PermissionGuideStep.Kind) -> Int {
        switch kind {
        case .addApp: return 3
        case .pickApp: return 2
        case .chooseOverride: return 0
        case .confirmItems: return 5
        case .turnOn: return 0
        case .authenticate: return 0
        }
    }
}

// MARK: - Motion

/// Walks through the beats and starts over, until the view goes away.
private struct PermissionGuideBeatLoop<Content: View>: View {
    let beats: [PermissionGuideBeat]
    let stillBeat: Int?
    let restingBeat: Int
    @ViewBuilder let content: (Int) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0

    var body: some View {
        content(min(stillBeat ?? (reduceMotion ? restingBeat : index), beats.count - 1))
            .task(id: reduceMotion) {
                guard stillBeat == nil, !reduceMotion else { return }
                index = 0
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(beats[index].seconds))
                    guard !Task.isCancelled else { return }
                    withAnimation(.smooth(duration: 0.4)) {
                        index = (index + 1) % beats.count
                    }
                }
            }
    }
}

/// Where the clickable parts of a drawing ended up; their size follows the
/// language of the Mac.
struct PermissionGuideTargets: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private extension View {
    func guideTarget(_ name: String) -> some View {
        anchorPreference(key: PermissionGuideTargets.self, value: .bounds) { [name: $0] }
    }
}

private struct PermissionGuidePointer: View {
    let beat: PermissionGuideBeat
    let targets: [String: Anchor<CGRect>]

    var body: some View {
        GeometryReader { proxy in
            if let anchor = targets[beat.target] {
                let rect = proxy[anchor].insetBy(dx: -4, dy: -4)
                PHTVRoundedRect(cornerRadius: min(rect.height / 2, 8))
                    .stroke(Color.orange, lineWidth: beat.isPressed ? 3 : 2)
                    .frame(width: rect.width, height: rect.height)
                    .shadow(color: .orange.opacity(beat.isPressed ? 0.8 : 0.35), radius: beat.isPressed ? 6 : 3)
                    .position(x: rect.midX, y: rect.midY)

                if beat.showsPointer {
                    Image(nsImage: NSCursor.arrow.image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(height: 22)
                        .scaleEffect(beat.isPressed ? 0.84 : 1, anchor: .topLeading)
                        .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
                        .position(x: min(rect.midX + min(rect.width * 0.25, 30), rect.maxX) + 6, y: rect.midY + 12)
                }
            }
        }
    }
}

private struct PermissionGuideBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(
            colors: colorScheme == .dark
                ? [Color(red: 0.24, green: 0.13, blue: 0.14), Color(red: 0.13, green: 0.12, blue: 0.16)]
                : [Color(red: 0.96, green: 0.90, blue: 0.84), Color(red: 0.89, green: 0.90, blue: 0.95)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Parts of a macOS window

private enum GuideInk {
    static let window = Color(nsColor: .windowBackgroundColor)
    static let card = Color.primary.opacity(0.055)
    static let button = Color.primary.opacity(0.11)
    static let bar = Color.primary.opacity(0.16)
    static let hairline = Color.primary.opacity(0.12)
}

private struct GuideWindowShape: View {
    var cornerRadius: CGFloat = 11
    var shadowOpacity: Double

    var body: some View {
        PHTVRoundedRect(cornerRadius: cornerRadius)
            .fill(GuideInk.window)
            .shadow(color: .black.opacity(shadowOpacity), radius: 10, y: 4)
            .overlay(PHTVRoundedRect(cornerRadius: cornerRadius).stroke(GuideInk.hairline, lineWidth: 0.5))
    }
}

/// Stands for text that does not matter for the step.
private struct GuideBar: View {
    var width: CGFloat
    var height: CGFloat = 4
    var opacity: Double = 1

    var body: some View {
        Capsule().fill(GuideInk.bar).frame(width: width, height: height).opacity(opacity)
    }
}

private struct GuideTrafficLights: View {
    var body: some View {
        HStack(spacing: 4) {
            ForEach([Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18), Color(red: 0.16, green: 0.79, blue: 0.25)], id: \.self) {
                Circle().fill($0).frame(width: 7, height: 7)
            }
        }
    }
}

private struct GuideButton: View {
    let title: String
    var isDefault = false
    var tint: Color?
    var fontSize: CGFloat = 8.5

    var body: some View {
        Text(title)
            .font(.system(size: fontSize, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(isDefault ? Color.white : tint ?? Color.primary)
            .padding(.horizontal, 7)
            .frame(height: 18)
            .background(PHTVRoundedRect(cornerRadius: 5).fill(isDefault ? Color.accentColor : GuideInk.button))
    }
}

private struct GuideAppIcon: View {
    var size: CGFloat

    var body: some View {
        Image(nsImage: NSApp?.applicationIconImage ?? NSImage())
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
    }
}

/// The System Settings window, cut off at the bottom of the drawing.
private struct GuideSettingsWindow<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                GuideTrafficLights().padding(.bottom, 4)
                ForEach(0..<8, id: \.self) { row in
                    let isSelected = row == 2
                    HStack(spacing: 4) {
                        PHTVRoundedRect(cornerRadius: 2.5)
                            .fill(isSelected ? Color.white : GuideInk.bar)
                            .frame(width: 9, height: 9)
                            .overlay {
                                if isSelected {
                                    Image(systemName: "hand.raised.fill")
                                        .font(.system(size: 5.5, weight: .bold))
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        Capsule()
                            .fill(isSelected ? Color.white.opacity(0.9) : GuideInk.bar)
                            .frame(width: [30, 24, 34, 28, 22, 32, 26, 30][row], height: 4)
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2.5)
                    .frame(width: 60, alignment: .leading)
                    .background(PHTVRoundedRect(cornerRadius: 4).fill(isSelected ? Color.accentColor : .clear))
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 9)
            .padding(.horizontal, 7)
            .frame(width: 74, alignment: .leading)
            .background(Color.primary.opacity(0.04))

            Rectangle().fill(GuideInk.hairline).frame(width: 0.5)

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 9.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(height: 12)
                content()
                Spacer(minLength: 0)
            }
            .padding(.top, 8)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 296, height: 230)
        .clipShape(PHTVRoundedRect(cornerRadius: 11))
        .background(GuideWindowShape(shadowOpacity: 0.22))
        .padding(.top, 14)
        .frame(width: PermissionGuideScene.designSize.width, height: PermissionGuideScene.designSize.height, alignment: .top)
        .clipped()
    }
}

/// A sheet on top of the dimmed window.
private struct GuideSheet<Content: View>: View {
    var size: CGSize
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            PHTVRoundedRect(cornerRadius: 11)
                .fill(GuideInk.window.opacity(0.45))
                .frame(width: 308, height: 230)
                .offset(y: 16)
            content()
                .frame(width: size.width, height: size.height)
                .clipShape(PHTVRoundedRect(cornerRadius: 11))
                .background(GuideWindowShape(shadowOpacity: 0.28))
        }
        .frame(width: PermissionGuideScene.designSize.width, height: PermissionGuideScene.designSize.height)
        .clipped()
    }
}

// MARK: - The drawings

private struct AddAppDrawing: View {
    let labels: PHTVSystemSettingsLabels
    let appName: String
    let isMenuOpen: Bool
    let isAppHighlighted: Bool

    var body: some View {
        GuideSettingsWindow(title: labels.permissionPane) {
            HStack(alignment: .top, spacing: 7) {
                PHTVRoundedRect(cornerRadius: 4)
                    .fill(Color.accentColor.gradient)
                    .frame(width: 16, height: 16)
                    .overlay(
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(.white)
                    )
                VStack(alignment: .leading, spacing: 4) {
                    GuideBar(width: 120)
                    GuideBar(width: 158, opacity: 0.6)
                    GuideBar(width: 96, opacity: 0.6)
                }
                .padding(.top, 2)
            }
            .padding(7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PHTVRoundedRect(cornerRadius: 7).fill(GuideInk.card))

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    PHTVRoundedRect(cornerRadius: 4).fill(GuideInk.bar).frame(width: 16, height: 16)
                    VStack(alignment: .leading, spacing: 4) {
                        GuideBar(width: 48)
                        GuideBar(width: 112, opacity: 0.6)
                    }
                }
                .padding(7)
                Rectangle().fill(GuideInk.hairline).frame(height: 0.5)
                HStack(spacing: 7) {
                    Image(systemName: "plus")
                        .frame(width: 13, height: 13)
                        .guideTarget("plus")
                    Rectangle().fill(GuideInk.hairline).frame(width: 0.5, height: 9)
                    Image(systemName: "minus").opacity(0.4)
                }
                .font(.system(size: 9, weight: .semibold))
                .padding(.horizontal, 7)
                .frame(height: 19)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.05))
            }
            .background(PHTVRoundedRect(cornerRadius: 7).fill(GuideInk.card))
            .clipShape(PHTVRoundedRect(cornerRadius: 7))
        }
        .overlay(alignment: .topLeading) {
            if isMenuOpen {
                menu
                    .offset(x: 112, y: 128)
                    .transition(.scale(scale: 0.9, anchor: .topLeading).combined(with: .opacity))
            }
        }
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(labels.chooseAppMenuItem)
                .font(.system(size: 9))
                .padding(.horizontal, 7)
            Rectangle().fill(GuideInk.hairline).frame(height: 0.5).padding(.horizontal, 7)
            Text(labels.recentlyRequested)
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
            HStack(spacing: 5) {
                GuideAppIcon(size: 12)
                Text(appName).font(.system(size: 9.5, weight: .medium))
                Spacer(minLength: 0)
            }
            .foregroundStyle(isAppHighlighted ? Color.white : Color.primary)
            .padding(.horizontal, 7)
            .frame(height: 18)
            .background(PHTVRoundedRect(cornerRadius: 5).fill(isAppHighlighted ? Color.accentColor : .clear))
            .guideTarget("app")
        }
        .lineLimit(1)
        .padding(.top, 6)
        .padding([.horizontal, .bottom], 4)
        .frame(width: 138)
        .background(GuideWindowShape(cornerRadius: 8, shadowOpacity: 0.3))
    }
}

/// The window to choose a file, on top of System Settings.
private struct PickAppDrawing: View {
    let labels: PHTVSystemSettingsLabels
    let appName: String
    let isAppSelected: Bool

    var body: some View {
        GuideSheet(size: CGSize(width: 300, height: 184)) {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    sidebar
                    Rectangle().fill(GuideInk.hairline).frame(width: 0.5)
                    files
                }
                Rectangle().fill(GuideInk.hairline).frame(height: 0.5)
                HStack(spacing: 11) {
                    Spacer(minLength: 0)
                    GuideButton(title: labels.cancelButton)
                    GuideButton(title: labels.openButton, isDefault: isAppSelected)
                        .guideTarget("open")
                }
                .padding(.horizontal, 11)
                .frame(height: 34)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(0..<6, id: \.self) { row in
                let isSelected = row == 1
                HStack(spacing: 4) {
                    Image(systemName: isSelected ? "square.grid.2x2.fill" : "folder.fill")
                        .font(.system(size: 7))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.7))
                        .frame(width: 9)
                    GuideBar(width: [30, 36, 26, 34, 22, 30][row])
                }
                .padding(.horizontal, 5)
                .frame(width: 62, height: 14, alignment: .leading)
                .background(PHTVRoundedRect(cornerRadius: 4).fill(isSelected ? GuideInk.button : .clear))
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 12)
        .padding(.horizontal, 6)
        .background(Color.primary.opacity(0.04))
    }

    private var files: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Capsule().fill(GuideInk.button).frame(width: 86, height: 13)
                    .overlay(GuideBar(width: 48))
                Spacer(minLength: 0)
                Capsule().fill(GuideInk.card).frame(width: 58, height: 13)
                    .overlay(alignment: .leading) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 6.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 5)
                    }
            }
            VStack(spacing: 1) {
                ForEach(0..<5, id: \.self) { row in
                    if row == 2 {
                        HStack(spacing: 6) {
                            GuideAppIcon(size: 14)
                            Text(appName).font(.system(size: 9.5, weight: .medium)).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(isAppSelected ? Color.white : Color.primary)
                        .padding(.horizontal, 6)
                        .frame(height: 21)
                        .background(PHTVRoundedRect(cornerRadius: 5).fill(isAppSelected ? Color.accentColor : .clear))
                        .guideTarget("app")
                    } else {
                        HStack(spacing: 6) {
                            PHTVRoundedRect(cornerRadius: 3.5).fill(GuideInk.bar).frame(width: 14, height: 14)
                            GuideBar(width: [62, 84, 0, 74, 52][row])
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 6)
                        .frame(height: 20)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 10)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
    }
}

private struct ChooseOverrideDrawing: View {
    let labels: PHTVSystemSettingsLabels
    let appName: String

    var body: some View {
        GuideSheet(size: CGSize(width: 302, height: 178)) {
            VStack(spacing: 0) {
                GuideAppIcon(size: 32)
                    .padding(.top, 14)
                Text(labels.chooseTitle(appName: appName))
                    .font(.system(size: 10.5, weight: .bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 7)
                    .padding(.horizontal, 16)
                VStack(spacing: 5) {
                    GuideBar(width: 206, opacity: 0.7)
                    GuideBar(width: 180, opacity: 0.7)
                    GuideBar(width: 214, opacity: 0.7)
                    GuideBar(width: 120, opacity: 0.7)
                }
                .padding(.top, 9)
                Spacer(minLength: 0)
                Rectangle().fill(GuideInk.hairline).frame(height: 0.5)
                HStack(spacing: 5) {
                    GuideButton(title: labels.overrideButton)
                        .guideTarget("override")
                    Spacer(minLength: 6)
                    GuideButton(title: labels.cancelButton)
                    GuideButton(title: labels.chooseAppsButton, isDefault: true)
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13, weight: .bold))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .red)
                                .offset(x: 6, y: -7)
                        }
                }
                .padding(.horizontal, 11)
                .frame(height: 38)
            }
        }
    }
}

private struct ConfirmItemsDrawing: View {
    let labels: PHTVSystemSettingsLabels
    let appName: String
    let confirmedCount: Int

    private static let rowHeight: CGFloat = 25
    private static let rowsHeight: CGFloat = 102

    private var isComplete: Bool { confirmedCount >= labels.reviewItems.count }

    var body: some View {
        GuideSheet(size: CGSize(width: 302, height: 198)) {
            VStack(spacing: 0) {
                HStack(spacing: 7) {
                    Image(systemName: "exclamationmark.octagon.fill")
                        .font(.system(size: 20))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Color(red: 0.85, green: 0.22, blue: 0.19))
                    Text(labels.reviewTitle(appName: appName))
                        .font(.system(size: 9.5, weight: .bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 12)
                .frame(height: 46)

                rows

                Rectangle().fill(GuideInk.hairline).frame(height: 0.5)
                HStack(spacing: 5) {
                    GuideButton(title: labels.allowButton, tint: isComplete ? .red : .secondary)
                        .opacity(isComplete ? 1 : 0.55)
                        .guideTarget("allow")
                    Spacer(minLength: 6)
                    GuideButton(title: labels.cancelButton)
                }
                .padding(.horizontal, 11)
                .frame(maxHeight: .infinity)
            }
        }
    }

    private var rows: some View {
        VStack(spacing: 4) {
            ForEach(Array(labels.reviewItems.enumerated()), id: \.offset) { index, item in
                let isConfirmed = index < confirmedCount
                HStack(spacing: 6) {
                    Image(systemName: isConfirmed ? "lock.open.fill" : "lock.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(isConfirmed ? Color.red : Color.secondary)
                        .frame(width: 12)
                    Text(item)
                        .font(.system(size: 8.5, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 4)
                    GuideButton(
                        title: isConfirmed ? labels.undoButton : labels.confirmButton,
                        tint: isConfirmed ? nil : .red,
                        fontSize: 8
                    )
                    .guideTarget("item\(index)")
                    .frame(width: 52, alignment: .trailing)
                }
                .padding(.horizontal, 7)
                .frame(height: Self.rowHeight)
                .background(PHTVRoundedRect(cornerRadius: 6).fill(GuideInk.card))
            }
        }
        .padding(.horizontal, 11)
        // The last items are below the fold here too: people have to scroll.
        .offset(y: confirmedCount >= 3 ? Self.rowsHeight - (Self.rowHeight + 4) * 5 + 4 : 0)
        .frame(height: Self.rowsHeight, alignment: .top)
        .clipped()
        .overlay(alignment: .topTrailing) {
            Capsule()
                .fill(Color.primary.opacity(0.35))
                .frame(width: 3, height: 62)
                .offset(x: -3, y: confirmedCount >= 3 ? 38 : 2)
        }
    }
}

private struct TurnOnDrawing: View {
    let labels: PHTVSystemSettingsLabels
    let appName: String
    let isOn: Bool

    var body: some View {
        GuideSettingsWindow(title: labels.permissionPane) {
            VStack(alignment: .leading, spacing: 4) {
                GuideBar(width: 170, opacity: 0.6)
                GuideBar(width: 120, opacity: 0.6)
            }
            VStack(spacing: 0) {
                row(icon: nil, name: nil, isOn: true)
                Rectangle().fill(GuideInk.hairline).frame(height: 0.5).padding(.leading, 30)
                row(icon: GuideAppIcon(size: 18), name: appName, isOn: isOn)
                    .background(Color.orange.opacity(0.07))
                Rectangle().fill(GuideInk.hairline).frame(height: 0.5).padding(.leading, 30)
                row(icon: nil, name: nil, isOn: false)
            }
            .background(PHTVRoundedRect(cornerRadius: 7).fill(GuideInk.card))
            .clipShape(PHTVRoundedRect(cornerRadius: 7))
        }
    }

    private func row(icon: GuideAppIcon?, name: String?, isOn: Bool) -> some View {
        HStack(spacing: 7) {
            if let icon {
                icon
            } else {
                PHTVRoundedRect(cornerRadius: 4).fill(GuideInk.bar).frame(width: 18, height: 18)
            }
            if let name {
                Text(name).font(.system(size: 10.5, weight: .medium))
            } else {
                GuideBar(width: 64)
            }
            Spacer(minLength: 0)
            Capsule()
                .fill(isOn ? Color.accentColor : GuideInk.bar)
                .frame(width: 24, height: 14)
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle().fill(.white).shadow(radius: 0.5).padding(1.5)
                }
                .guideTarget(name == nil ? "other" : "switch")
        }
        .padding(.horizontal, 8)
        .frame(height: 32)
    }
}

private struct AuthenticateDrawing: View {
    let isDone: Bool

    var body: some View {
        GuideSheet(size: CGSize(width: 156, height: 176)) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "touchid")
                    .font(.system(size: 36, weight: .regular))
                    .foregroundStyle(isDone ? Color.green : Color(red: 0.95, green: 0.32, blue: 0.36))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 42, height: 42)
                    .guideTarget("touch")
                VStack(alignment: .leading, spacing: 5) {
                    GuideBar(width: 122, height: 5)
                    GuideBar(width: 108, height: 5)
                    GuideBar(width: 74, height: 5)
                    GuideBar(width: 116, opacity: 0.6)
                    GuideBar(width: 88, opacity: 0.6)
                }
                .padding(.top, 12)
                Spacer(minLength: 0)
                VStack(spacing: 5) {
                    ForEach(0..<2, id: \.self) { index in
                        Capsule()
                            .fill(GuideInk.button)
                            .frame(height: 18)
                            .overlay(GuideBar(width: index == 0 ? 64 : 26))
                    }
                }
            }
            .padding(14)
        }
    }
}
