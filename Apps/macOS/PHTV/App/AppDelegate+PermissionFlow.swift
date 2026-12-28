//
//  AppDelegate+PermissionFlow.swift
//  PHTV
//
//  Permission request and recovery flow.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import ApplicationServices
import Foundation

/// How long someone who already set PHTV up is left alone after launch.
/// Right after login or a macOS update, macOS can answer "not allowed" for a
/// few seconds although nothing was taken away.
private let phtvPermissionLaunchGracePeriod: TimeInterval = 12

@MainActor @objc extension AppDelegate {
    /// Shows the setup: from the start on a new Mac, at the permission step
    /// for someone who has seen the rest.
    func askPermission() {
        AppState.shared.requestedSetupStep = UserDefaults.standard.bool(forKey: UserDefaultsKey.onboardingCompleted)
            ? OnboardingView.permissionStepIndex
            : 0
        SettingsWindowHelper.openSettingsAfterLaunch()
    }

    /// Asks at launch when the permission is missing, once the answer is sure.
    @nonobjc
    func askForMissingPermissionAtLaunch() {
        guard UserDefaults.standard.bool(forKey: UserDefaultsKey.onboardingCompleted) else {
            askPermission()
            return
        }

        permissionGuidancePresentationTask?.cancel()
        permissionGuidancePresentationTask = Task { @MainActor [weak self] in
            let deadline = Date().addingTimeInterval(phtvPermissionLaunchGracePeriod)
            while Date() < deadline {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                if PHTVTypingPermission.isTrusted() {
                    NSLog("[PermissionFlow] Permission answered late after launch; nothing to ask")
                    self?.checkAccessibilityStatus()
                    return
                }
            }
            self?.askPermission()
        }
    }

    /// macOS can refuse the keyboard for a moment right after login, and PHTV
    /// gets it a second later. Settings says what is wrong, so it opens only
    /// for someone who still cannot type.
    @nonobjc
    func openSettingsIfTypingStaysOff() {
        permissionGuidancePresentationTask?.cancel()
        permissionGuidancePresentationTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(phtvPermissionLaunchGracePeriod))
            guard !Task.isCancelled, let self,
                  PHTVSecureInputService.isSessionOnConsole(),
                  !self.currentTypingRuntimeHealthSnapshot().isTypingPermissionReady else { return }
            SettingsWindowHelper.openSettingsWindow()
        }
    }

    /// Moves a missing permission forward. System Settings only ever opens
    /// because the person asked for it: a window that appears by itself, on
    /// top of the explanation, is what made this step confusing.
    @nonobjc
    func continuePermissionGuidanceIfNeeded(forceOpenSystemSettings: Bool = false) {
        let runtimeHealth = currentTypingRuntimeHealthSnapshot()
        if runtimeHealth.phase == .relaunchPending {
            return
        }

        let step = runtimeHealth.guidanceStep
        guard step != .ready else {
            lastPresentedPermissionGuidanceStep = nil
            return
        }

        guard forceOpenSystemSettings || step != lastPresentedPermissionGuidanceStep else {
            return
        }

        lastPresentedPermissionGuidanceStep = step

        switch step {
        case .accessibility:
            guard forceOpenSystemSettings else { return }
            NSLog("[PermissionFlow] Opening the permission guide")
            PermissionGuideController.shared.start()
        case .waitingForEventTap:
            NSLog("[PermissionFlow] Retrying event tap initialization")
            retryTypingPermissionRecovery(reason: "permission-guidance")
        case .ready:
            break
        }
    }

    @nonobjc
    func retryTypingPermissionRecovery(reason: String = "manual-permission-retry") {
        PHTVManager.invalidatePermissionCache()
        publishTypingPermissionState(eventTapReady: false)
        requestEventTapRecovery(reason: reason, force: true)
    }
}
