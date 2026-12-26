//
//  PermissionGuideController.swift
//  PHTV
//
//  Walks someone through System Settings until PHTV may type.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Observation

/// Opens the right pane, puts a small guide beside it and follows along: the
/// guide shows the next click by watching which System Settings window is
/// open, and closes on its own once macOS grants the permission.
@MainActor
@Observable
final class PermissionGuideController {
    static let shared = PermissionGuideController()

    enum Phase: Equatable {
        /// The person has something to do in System Settings.
        case guiding
        /// Allowed for a few apps only, which types nothing.
        case chosenAppsOnly
        /// Allowed; the keyboard tap is starting.
        case starting
        case ready
    }

    let flow: PermissionGuideFlow
    let labels: PHTVSystemSettingsLabels
    let appName: String
    /// Written anew each time: people can switch PHTV's language in the setup.
    var steps: [PermissionGuideStep] { flow.steps(labels: labels, appName: appName, picksFile: picksFile) }

    private(set) var phase: Phase = .guiding
    private(set) var stage: PHTVSystemSettingsStage = .closed
    /// The step System Settings is waiting for.
    private(set) var currentStepIndex = 0
    /// The guide beside System Settings is on screen.
    private(set) var isGuideVisible = false
    /// System Settings was open and got closed before the permission came.
    private(set) var isSettingsClosed = false
    /// The person opened System Settings from here at least once.
    private(set) var hasStarted = false
    /// The + button opens a window to choose a file instead of its menu.
    private(set) var picksFile = false

    @ObservationIgnored private var panel: PermissionGuidePanel?
    @ObservationIgnored private var followTask: Task<Void, Never>?
    @ObservationIgnored private var hasSeenSettings = false
    @ObservationIgnored private var ticksElsewhere = 0
    @ObservationIgnored private var confirmation = PermissionGuideConfirmation()

    private static let followInterval: Duration = .milliseconds(300)

    init(
        flow: PermissionGuideFlow = .current,
        labels: PHTVSystemSettingsLabels = .current,
        appName: String = PermissionGuideController.bundleDisplayName
    ) {
        self.flow = flow
        self.labels = labels
        self.appName = appName
    }

    /// The name System Settings lists this app under.
    static var bundleDisplayName: String {
        let info = Bundle.main.localizedInfoDictionary ?? Bundle.main.infoDictionary
        return info?["CFBundleDisplayName"] as? String
            ?? Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String
            ?? Bundle.main.infoDictionary?["CFBundleName"] as? String
            ?? "PHTV"
    }

    var currentStep: PermissionGuideStep {
        steps[min(currentStepIndex, steps.count - 1)]
    }

    /// Something on screen is already explaining the permission.
    var isOnScreen: Bool { isGuideVisible || isSetupOpen }

    /// Opens System Settings at the permission with the guide beside it.
    func start() {
        PHTVManager.invalidatePermissionCache()
        hasStarted = true
        isSettingsClosed = false
        hasSeenSettings = false
        ticksElsewhere = 0
        confirmation = PermissionGuideConfirmation()
        currentStepIndex = 0
        updatePhase()
        guard phase != .ready else { return }

        PHTVAccessibilityService.openAccessibilityPreferences()
        picksFile = !PHTVTypingPermission.isRecentlyRequested
        showGuide()
        follow()
    }

    /// Clears what macOS remembers about PHTV and starts over. Helps when an
    /// old entry is on but no longer matches this copy of the app, and when
    /// "Choose Apps" was picked by mistake.
    func resetAndStart() {
        PHTVAccessibilityService.resetPermissionEntry()
        start()
    }

    var canReset: Bool { PHTVAccessibilityService.canResetPermissionEntry }

    func close() {
        followTask?.cancel()
        followTask = nil
        panel?.close()
        panel = nil
        isGuideVisible = false
    }

    // MARK: - Following along

    private func showGuide() {
        let panel = panel ?? PermissionGuidePanel(controller: self)
        self.panel = panel
        panel.show(beside: PHTVSystemSettingsWindowTracker.current().settingsBounds)
        isGuideVisible = true
    }

    private func follow() {
        followTask?.cancel()
        followTask = Task { @MainActor [weak self] in
            var readySince: Date?
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.followInterval)
                await PHTVTypingPermission.settleUnclearAnswer()
                guard let self, !Task.isCancelled else { return }

                self.updatePhase()
                self.updateStage(PHTVSystemSettingsWindowTracker.current())
                self.stayListed()
                if self.phase == .starting {
                    // The one-second monitor would get there too; this is sooner.
                    AppDelegate.current()?.checkAccessibilityStatus()
                } else if self.phase == .ready {
                    let since = readySince ?? Date()
                    readySince = since
                    if Date().timeIntervalSince(since) >= 1.6 {
                        self.finish()
                        return
                    }
                }
            }
        }
    }

    /// Reads the permission again for a screen that shows this guide.
    func refreshPhase() {
        guard followTask == nil else { return }
        updatePhase()
    }

    private func updatePhase() {
        let newPhase: Phase
        switch PHTVTypingPermission.grant() {
        case .missing: newPhase = .guiding
        case .chosenAppsOnly: newPhase = .chosenAppsOnly
        case .unconfirmed: newPhase = .starting
        case .full:
            let isReady = PHTVManager.isInited() && PHTVManager.isEventTapEnabled()
            newPhase = isReady ? .ready : .starting
        }
        if phase != newPhase { phase = newPhase }
    }

    /// macOS drops PHTV from "Recently Requested" after a few minutes, and
    /// not everyone gets to the + button by then.
    private func stayListed() {
        guard flow == .addWithOverride, phase == .guiding, stage == .list else { return }
        PHTVTypingPermission.renewRequestIfNeeded()
    }

    private func updateStage(_ snapshot: PHTVSystemSettingsWindowTracker.Snapshot) {
        if stage != snapshot.stage { stage = snapshot.stage }
        // What the + button really opened beats any guess.
        switch snapshot.stage {
        case .addMenu where picksFile: picksFile = false
        case .appPicker where !picksFile: picksFile = true
        default: break
        }
        if let index = flow.stepIndex(for: snapshot.stage), index != currentStepIndex {
            currentStepIndex = index
        }
        if snapshot.settingsBounds != nil {
            hasSeenSettings = true
        }
        let isClosed = hasSeenSettings
            && snapshot.settingsBounds == nil
            && !snapshot.isOutOfSight
            && phase != .ready
        if isSettingsClosed != isClosed { isSettingsClosed = isClosed }
        panel?.follow(snapshot.settingsBounds)
        stepAsideIfNeeded(snapshot)

        if confirmation.needsRelaunch(stage: snapshot.stage, isGranted: phase != .guiding, now: Date()) {
            NSLog("[PermissionGuide] Confirmed in System Settings but still reported missing; relaunching")
            AppDelegate.current()?.relaunchAppAfterPermissionGrant()
        }
    }

    /// The guide belongs to System Settings: it leaves with it when the
    /// person turns to another app, and comes back with it.
    private func stepAsideIfNeeded(_ snapshot: PHTVSystemSettingsWindowTracker.Snapshot) {
        let isElsewhere = snapshot.isOutOfSight || (snapshot.settingsBounds != nil && Self.isAnotherAppInFront)
        // Apps change places in more than one step; one look is not enough.
        ticksElsewhere = isElsewhere ? ticksElsewhere + 1 : 0
        panel?.setAside(ticksElsewhere >= 2)
    }

    /// Dialogs of macOS itself, such as Touch ID, are no reason to leave.
    private static var isAnotherAppInFront: Bool {
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        return app.activationPolicy == .regular
            && app.bundleIdentifier != PHTVSystemSettingsWindowTracker.settingsBundleIdentifier
            && app != .current
    }

    private func finish() {
        close()
        // Someone in the middle of the setup goes on there. Anyone else just
        // goes back to typing.
        if !UserDefaults.standard.bool(forKey: UserDefaultsKey.onboardingCompleted) || isSetupOpen {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    /// The setup shows this controller's steps while it is on screen.
    @ObservationIgnored var isSetupOpen = false

#if DEBUG
    /// Puts the guide into a state without System Settings, for tests.
    func showForTesting(step: Int, phase: Phase = .guiding, isSettingsClosed: Bool = false, picksFile: Bool = false) {
        currentStepIndex = step
        self.phase = phase
        self.isSettingsClosed = isSettingsClosed
        self.picksFile = picksFile
    }
#endif
}

/// macOS can go on telling a running app "not allowed" after the person
/// confirmed; a fresh start of the app reads the new answer. Confirming ends
/// with every sheet closed, cancelling goes back to the warning.
struct PermissionGuideConfirmation {
    static let patience: TimeInterval = 5

    private var lastAuthentication: Date?
    private var confirmedAt: Date?
    private var hasAsked = false

    mutating func needsRelaunch(stage: PHTVSystemSettingsStage, isGranted: Bool, now: Date) -> Bool {
        if isGranted {
            confirmedAt = nil
            lastAuthentication = nil
            return false
        }
        switch stage {
        case .authentication:
            lastAuthentication = now
            confirmedAt = nil
        case .list:
            if let last = lastAuthentication, now.timeIntervalSince(last) <= 2 {
                confirmedAt = confirmedAt ?? now
            }
        case .addMenu, .appPicker, .chooseAccess, .closed, .other:
            lastAuthentication = nil
            confirmedAt = nil
        case .review:
            confirmedAt = nil
        }
        guard !hasAsked, let confirmedAt, now.timeIntervalSince(confirmedAt) >= Self.patience else { return false }
        hasAsked = true
        return true
    }
}
