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
        NotificationCenter.default.post(name: NotificationName.showSettings, object: nil)

        permissionGuidancePresentationTask?.cancel()
        permissionGuidancePresentationTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }

            var userInfo: [String: Any]?
            if UserDefaults.standard.bool(forKey: UserDefaultsKey.onboardingCompleted) {
                userInfo = [NotificationUserInfoKey.onboardingInitialStep: OnboardingView.permissionStepIndex]
            }
            NotificationCenter.default.post(name: NotificationName.showOnboarding, object: nil, userInfo: userInfo)
        }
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
