//
//  PHTVTemporarySettings.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// App rules and keyboards in other scripts change a setting only while they
/// apply, but the setting itself is saved like any other. When PHTV ended in
/// that state, an update or a restart of the Mac left the user in English, or
/// with step-by-step typing everywhere. So the user's own value is kept beside
/// it and put back at the next launch.
enum PHTVTemporarySettings {
    private static let ownValues = [
        UserDefaultsKey.inputMethod: UserDefaultsKey.inputMethodBeforeRule,
        UserDefaultsKey.sendKeyStepByStep: UserDefaultsKey.sendKeyStepByStepBeforeRule,
    ]

    /// Saves a value that holds only while a rule applies.
    static func set(_ value: Int, forKey key: String, defaults: UserDefaults = .standard) {
        if let ownKey = ownValues[key], defaults.object(forKey: ownKey) == nil {
            defaults.set(defaults.integer(forKey: key), forKey: ownKey)
        }
        defaults.set(value, forKey: key)
    }

    /// The value saved now is the user's own again.
    static func end(forKey key: String, defaults: UserDefaults = .standard) {
        if let ownKey = ownValues[key] { defaults.removeObject(forKey: ownKey) }
    }

    /// At launch no rule applies yet.
    static func restoreOwnValues(defaults: UserDefaults = .standard) {
        for (key, ownKey) in ownValues {
            guard defaults.object(forKey: ownKey) != nil else { continue }
            defaults.set(defaults.integer(forKey: ownKey), forKey: key)
            defaults.removeObject(forKey: ownKey)
        }
    }
}
