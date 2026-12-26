//
//  PHTVRecentPermissionRequest.swift
//  PHTV
//
//  How long System Settings offers PHTV after it asked for the permission.
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// Since macOS 27.3 the + button of the permission pane lists the apps that
/// asked lately under "Recently Requested". Eight minutes after asking an app
/// drops off, and with no app left the button skips its menu and opens a
/// window to choose a file (measured on macOS 27.3.1).
struct PHTVRecentPermissionRequest: Equatable, Sendable {
    static let lifetime: TimeInterval = 8 * 60
    /// Soon enough that PHTV stays listed while someone takes their time.
    static let renewalAge: TimeInterval = 5 * 60

    var requestedAt: Date?

    func isListed(now: Date) -> Bool {
        guard let requestedAt else { return false }
        return now.timeIntervalSince(requestedAt) < Self.lifetime
    }

    func needsRenewal(now: Date) -> Bool {
        guard let requestedAt else { return true }
        return now.timeIntervalSince(requestedAt) >= Self.renewalAge
    }
}
