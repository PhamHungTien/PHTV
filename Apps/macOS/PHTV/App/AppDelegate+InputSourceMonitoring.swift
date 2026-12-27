//
//  AppDelegate+InputSourceMonitoring.swift
//  PHTV
//
//  Input source and appearance monitoring.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import AppKit
import Carbon
import Foundation

private let phtvDefaultsKeyInputMethod = UserDefaultsKey.inputMethod
private let phtvNotificationLanguageChangedFromObjC = NotificationName.languageChangedFromObjC
private let phtvInputSourceChangedNotification =
    Notification.Name(rawValue: kTISNotifySelectedKeyboardInputSourceChanged as String)
private let phtvAppearanceChangedNotification = Notification.Name("AppleInterfaceThemeChangedNotification")

private func phtvInputSourceProperty(_ inputSource: TISInputSource, _ key: CFString) -> AnyObject? {
    guard let rawValue = TISGetInputSourceProperty(inputSource, key) else {
        return nil
    }
    return Unmanaged<AnyObject>.fromOpaque(rawValue).takeUnretainedValue()
}

@MainActor extension AppDelegate {
    private func resetInputSourceTrackingState() {
        isInNonLatinInputSource = false
        savedLanguageBeforeNonLatin = 0
    }

    @objc func observeAppearanceChanges() {
        guard appearanceObserver == nil else { return }

        appearanceObserver = makeNotificationTask(
            center: DistributedNotificationCenter.default(),
            name: phtvAppearanceChangedNotification
        ) { appDelegate, notification in
            appDelegate.handleAppearanceChanged(notification)
        }
    }

    @objc func handleAppearanceChanged(_ notification: Notification) {
        _ = notification
        fillData()
    }

    func isLatinInputSource(_ inputSource: TISInputSource?) -> Bool {
        PHTVInputSourceLanguageService.isLatinInputSource(inputSource)
    }

    @objc func handleInputSourceChanged(_ notification: Notification) {
        _ = notification
        PHTVManager.invalidateLayoutCache()
        PHTVInputSourceLanguageService.inputSourceDidChange()
        PHTVVietnameseInputMethodGuard.shared.refresh(reason: "changed", sourceChanged: true)
        syncCurrentInputSourceState(reason: "changed")
        notifyInputSourcePresentationChanged()
    }

    private func syncCurrentInputSourceState(reason: String) {
        if PHTVManager.otherLanguageMode() == 0 {
            resetInputSourceTrackingState()
            return
        }

        guard let currentInputSource = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return
        }

        let isLatin = isLatinInputSource(currentInputSource)
        let localizedName = phtvInputSourceProperty(currentInputSource, kTISPropertyLocalizedName) as? String
        let sourceID = phtvInputSourceProperty(currentInputSource, kTISPropertyInputSourceID) as? String
        let displayName = localizedName ?? sourceID ?? "Unknown"

        let currentLanguage = Int(PHTVManager.currentLanguage())

        if !isLatin && !isInNonLatinInputSource {
            savedLanguageBeforeNonLatin = currentLanguage
            isInNonLatinInputSource = true

            if currentLanguage != 0 {
                NSLog("[InputSource] %@: non-Latin keyboard %@ -> auto-switching PHTV to English", reason, displayName)
                applyInputMethodLanguage(0)
            }
            return
        }

        if isLatin && isInNonLatinInputSource {
            isInNonLatinInputSource = false

            if savedLanguageBeforeNonLatin != 0 && currentLanguage == 0 && isInExcludedApp {
                // The rule of this app still asks for English. Vietnamese comes
                // back when the user leaves it.
                savedLanguageBeforeExclusion = savedLanguageBeforeNonLatin
            } else if savedLanguageBeforeNonLatin != 0 && currentLanguage == 0 {
                NSLog("[InputSource] %@: Latin keyboard %@ -> restoring PHTV to Vietnamese", reason, displayName)
                applyInputMethodLanguage(savedLanguageBeforeNonLatin)
                PHTVTemporarySettings.end(forKey: phtvDefaultsKeyInputMethod)
            }
            applyRememberedAppState()
        }
    }

    @objc func startInputSourceMonitoring() {
        let isStarting = inputSourceObserver == nil
        if isStarting {
            resetInputSourceTrackingState()

            inputSourceObserver = makeNotificationTask(
                center: DistributedNotificationCenter.default(),
                name: phtvInputSourceChangedNotification
            ) { appDelegate, notification in
                appDelegate.handleInputSourceChanged(notification)
            }

            NSLog("[InputSource] Started monitoring input source changes")
        }

        if isStarting {
            // Whoever starts PHTV wants it to type.
            PHTVVietnameseInputMethodGuard.shared.choosePHTV(reason: "start")
        } else {
            PHTVVietnameseInputMethodGuard.shared.refresh(reason: "resumed")
        }
        syncCurrentInputSourceState(reason: "monitoring-start")
        notifyInputSourcePresentationChanged()
    }

    @objc func stopInputSourceMonitoring() {
        if let appearanceObserver {
            appearanceObserver.cancel()
            self.appearanceObserver = nil
        }

        if let inputSourceObserver {
            inputSourceObserver.cancel()
            self.inputSourceObserver = nil
        }

        resetInputSourceTrackingState()
    }

    private func applyInputMethodLanguage(_ language: Int) {
        PHTVManager.setCurrentLanguage(Int32(language))
        let effectiveLanguage = Int(PHTVManager.currentLanguage())
        PHTVTemporarySettings.set(effectiveLanguage, forKey: phtvDefaultsKeyInputMethod)
        PHTVManager.requestNewSession()
        fillData()

        NotificationCenter.default.post(name: phtvNotificationLanguageChangedFromObjC,
                                        object: NSNumber(value: effectiveLanguage))
    }

    private func notifyInputSourcePresentationChanged() {
        NotificationCenter.default.post(name: NotificationName.inputSourceChanged, object: nil)
    }
}
