//
//  PHTVSmartSwitchPersistenceService.swift
//  PHTV
//
//  Persists Smart Switch runtime data to UserDefaults.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation
import os

@objcMembers
final class PHTVSmartSwitchPersistenceService: NSObject {
    private static let generation = OSAllocatedUnfairLock(initialState: UInt64(0))

    /// Queued snapshots from before an import must not overwrite restored data.
    @MainActor class func invalidatePendingWrites() {
        generation.withLock { $0 &+= 1 }
    }
    private static let keySmartSwitchData = "smartSwitchKey"
    private static let keyInputMethod = "InputMethod"
    private static let keyCodeTable = "CodeTable"

    private class func persistOnMain(_ action: @escaping @MainActor @Sendable () -> Void) {
        // Settings can be read back at any time. Stored later, the values of
        // the app before would come back into the engine.
        if Thread.isMainThread {
            MainActor.assumeIsolated(action)
            return
        }
        let token = generation.withLock { $0 }
        Task { @MainActor in
            guard generation.withLock({ $0 == token }) else { return }
            action()
        }
    }

    @objc class func saveSmartSwitchData(_ data: Data) {
        persistOnMain {
            let defaults = UserDefaults.standard
            if defaults.data(forKey: keySmartSwitchData) != data {
                defaults.set(data, forKey: keySmartSwitchData)
            }
        }
    }

    @objc class func saveInputMethod(_ language: Int32) {
        let value = Int(language)
        persistOnMain {
            let defaults = UserDefaults.standard
            if defaults.object(forKey: keyInputMethod) as? Int != value {
                defaults.set(value, forKey: keyInputMethod)
            }
        }
    }

    @objc class func saveCodeTable(_ codeTable: Int32) {
        let value = Int(codeTable)
        persistOnMain {
            let defaults = UserDefaults.standard
            if defaults.object(forKey: keyCodeTable) as? Int != value {
                defaults.set(value, forKey: keyCodeTable)
            }
        }
    }
}
