//
//  PHSilentUserDriver.swift
//  PHTV
//
//  Silent Sparkle update user driver.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Foundation
import Sparkle

final class PHSilentUserDriver: SPUStandardUserDriver {
    /// Someone asked for this check, or chose to install what it found. They
    /// are told when it fails; a check PHTV makes by itself fails silently.
    private var someoneIsWaiting = false
    private var autoInstallingCurrentSession = false

    override init(hostBundle: Bundle, delegate: SPUStandardUserDriverDelegate?) {
        super.init(hostBundle: hostBundle, delegate: delegate)
        NSLog("[PHSilentUserDriver] Initialized - automatic future installs enabled")
    }

    override func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        someoneIsWaiting = true
        autoInstallingCurrentSession = false
        super.showUserInitiatedUpdateCheck(cancellation: cancellation)
    }

    override func showUpdateFound(with appcastItem: SUAppcastItem,
                                  state: SPUUserUpdateState,
                                  reply: @escaping (SPUUserUpdateChoice) -> Void) {
        UserDefaults.standard.enforceStableUpdateChannel()
        someoneIsWaiting = state.userInitiated

        NSLog("[PHSilentUserDriver] Update found: %@ (stage: %ld, userInitiated: %@, autoInstall: %@)",
              appcastItem.displayVersionString,
              state.stage.rawValue,
              state.userInitiated ? "YES" : "NO",
              automaticInstallEnabled ? "YES" : "NO")

        let info: [String: String] = [
            "version": appcastItem.displayVersionString,
            "releaseNotes": appcastItem.itemDescription ?? "",
            "downloadURL": appcastItem.fileURL?.absoluteString ?? ""
        ]
        NotificationCenter.default.post(name: NotificationName.sparkleUpdateFound, object: info)

        if shouldInstallAutomatically(appcastItem: appcastItem, state: state) {
            autoInstallingCurrentSession = true
            NSLog("[PHSilentUserDriver] Future auto-install preference is enabled - installing update without another prompt")
            reply(.install)
            return
        }

        autoInstallingCurrentSession = false
        super.showUpdateFound(with: appcastItem, state: state) { [weak self] choice in
            if choice == .install { self?.someoneIsWaiting = true }
            reply(choice)
        }
    }

    override func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
        let nsError = error as NSError
        NSLog("[PHSilentUserDriver] No update found (someone is waiting: %@, error: %@)",
              someoneIsWaiting ? "YES" : "NO",
              nsError.localizedDescription.isEmpty ? "none" : nsError.localizedDescription)

        guard someoneIsWaiting else {
            resetSession()
            acknowledgement()
            return
        }

        super.showUpdateNotFoundWithError(error) { [weak self] in
            self?.resetSession()
            acknowledgement()
        }
    }

    override func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
        let nsError = error as NSError
        NSLog("[PHSilentUserDriver] Updater error: %@ (code: %ld, someone is waiting: %@)",
              nsError.localizedDescription,
              nsError.code,
              someoneIsWaiting ? "YES" : "NO")

        guard someoneIsWaiting else {
            resetSession()
            acknowledgement()
            return
        }

        super.showUpdaterError(error) { [weak self] in
            self?.resetSession()
            acknowledgement()
        }
    }

    override func showDownloadInitiated(cancellation: @escaping () -> Void) {
        NSLog("[PHSilentUserDriver] Download initiated")
        guard !autoInstallingCurrentSession else { return }
        super.showDownloadInitiated(cancellation: cancellation)
    }

    override func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        guard autoInstallingCurrentSession || automaticInstallEnabled else {
            super.showReady(toInstallAndRelaunch: reply)
            return
        }

        NSLog("[PHSilentUserDriver] Ready to install and relaunch - continuing automatically")
        reply(.install)
    }

    override func showUpdateInstalledAndRelaunched(_ relaunched: Bool,
                                                   acknowledgement: @escaping () -> Void) {
        NSLog("[PHSilentUserDriver] Update installed (relaunched: %@)", relaunched ? "YES" : "NO")
        resetSession()
        acknowledgement()
    }

    /// PHTV stays in front after its last window closes, and what someone
    /// types next would reach no one. The app they were in still has its menu
    /// bar on the screen.
    override func dismissUpdateInstallation() {
        super.dismissUpdateInstallation()
        guard NSApp.isActive,
              !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }),
              let appInUse = NSWorkspace.shared.menuBarOwningApplication,
              appInUse != .current else { return }
        _ = appInUse.activate()
    }

    private var automaticInstallEnabled: Bool {
        UserDefaults.standard.bool(
            forKey: UserDefaultsKey.autoInstallUpdates,
            default: Defaults.autoInstallUpdates
        )
    }

    private func shouldInstallAutomatically(appcastItem: SUAppcastItem, state: SPUUserUpdateState) -> Bool {
        guard automaticInstallEnabled else { return false }
        guard !state.userInitiated else { return false }
        // Downloaded but not installed: macOS wants an administrator's password
        // for it. The person learns what it is for before being asked.
        guard state.stage != .downloaded else { return false }
        guard !appcastItem.isInformationOnlyUpdate else { return false }
        guard !appcastItem.isMajorUpgrade else { return false }
        return true
    }

    private func resetSession() {
        someoneIsWaiting = false
        autoInstallingCurrentSession = false
    }
}
