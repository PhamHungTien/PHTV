//
//  PermissionGuideTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import XCTest
@testable import PHTV

private func macOS(_ major: Int, _ minor: Int) -> OperatingSystemVersion {
    OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
}

// MARK: - Words of System Settings

final class SystemSettingsLabelsTests: XCTestCase {
    private func labels(
        _ languages: [String],
        _ version: OperatingSystemVersion,
        tables: [PHTVSystemSettingsLabels.Source: PHTVSystemSettingsLabels.Table] = [:]
    ) -> PHTVSystemSettingsLabels {
        PHTVSystemSettingsLabels.load(
            preferredLanguages: languages,
            operatingSystemVersion: version,
            table: { tables[$0] ?? [:] }
        )
    }

    func testBuiltInNamesFollowTheVersionOfMacOS() {
        XCTAssertEqual(labels(["vi-VN"], macOS(26, 4)).permissionPane, "Trợ năng")
        XCTAssertEqual(labels(["en-US"], macOS(26, 4)).permissionPane, "Accessibility")
        XCTAssertEqual(labels(["en-US"], macOS(27, 1)).permissionPane, "Device Control and Data Access")
        XCTAssertEqual(labels(["en-US"], macOS(27, 3)).permissionPane, "System & App Protection Override")
        XCTAssertEqual(labels(["vi-VN"], macOS(27, 3)).permissionPane, "Ghi đè biện pháp bảo vệ hệ thống & ứng dụng")
        XCTAssertEqual(labels(["en-US"], macOS(28, 0)).permissionPane, "System & App Protection Override")
    }

    func testWordsOfMacOSReplaceTheBuiltInOnes() {
        let pane: PHTVSystemSettingsLabels.Table = [
            "en": ["ACCESSIBILITY": "New Name", "ACCESSIBILITY_ADD_BYPASS": "Override"],
            "ja": ["ACCESSIBILITY": "システムとアプリの保護の上書き"],
        ]
        let japanese = labels(["ja-JP", "en-JP"], macOS(27, 3), tables: [.privacyPane: pane])
        XCTAssertEqual(japanese.permissionPane, "システムとアプリの保護の上書き")
        // Missing in Japanese: English of macOS, then PHTV's own copy.
        XCTAssertEqual(japanese.overrideButton, "Override")
        XCTAssertEqual(japanese.chooseAppsButton, "Choose Apps")
    }

    func testRegionalTableFallsBackToItsLanguage() {
        let pane: PHTVSystemSettingsLabels.Table = [
            "en": ["ACCESSIBILITY": "Full", "ACCESSIBILITY_ADD_BYPASS": "Override"],
            "en_GB": ["ACCESSIBILITY": "British"],
        ]
        let british = labels(["en-GB"], macOS(27, 3), tables: [.privacyPane: pane])
        XCTAssertEqual(british.permissionPane, "British")
        XCTAssertEqual(british.overrideButton, "Override")
    }

    func testOnlyTheWordsOfTheMacCount() {
        let table = PHTVSystemSettingsLabels.table(from: [
            "en~mac": ["NAME": "System Settings"],
            "en~appletv": ["NAME": "Sprocket"],
            "vi": ["NAME": "Cài đặt", "OTHER": "Khác"],
            "vi~mac": ["NAME": "Cài đặt hệ thống"],
            "vi~ipad": ["NAME": "iPad"],
            "LocProvenance": 1,
        ])
        XCTAssertEqual(table, [
            "en": ["NAME": "System Settings"],
            "vi": ["NAME": "Cài đặt hệ thống", "OTHER": "Khác"],
        ])
    }

    /// The name of System Settings as this very Mac writes it.
    func testThisMacNamesSystemSettings() {
        XCTAssertEqual(PHTVSystemSettingsLabels.load(preferredLanguages: ["en-US"]).settingsApp, "System Settings")
        XCTAssertEqual(
            PHTVSystemSettingsLabels.load(preferredLanguages: ["vi-VN"]).settingsApp.lowercased(),
            "cài đặt hệ thống"
        )
        XCTAssertEqual(PHTVSystemSettingsLabels.load(preferredLanguages: ["en-US"]).openButton, "Open")
        XCTAssertEqual(PHTVSystemSettingsLabels.load(preferredLanguages: ["vi-VN"]).openButton, "Mở")
    }

    func testTitlesCarryTheAppName() {
        let vietnamese = labels(["vi-VN"], macOS(27, 3))
        XCTAssertEqual(vietnamese.chooseTitle(appName: "PHTV"), "Chọn các ứng dụng mà “PHTV” sẽ điều khiển")
        XCTAssertFalse(vietnamese.reviewTitle(appName: "PHTV").contains("%"))
    }

    /// The files PHTV reads on this very Mac still have the words it needs.
    func testThisMacAnswersForTheCurrentFlow() throws {
        guard PermissionGuideFlow.current == .addWithOverride else {
            throw XCTSkip("Needs macOS 27.3 or later")
        }
        let table = PHTVSystemSettingsLabels.readTable(.privacyPane)
        try XCTSkipIf(table.isEmpty, "This macOS keeps its texts elsewhere")
        for key in ["ACCESSIBILITY", "ACCESSIBILITY_ADD_BYPASS", "ACCESSIBILITY_ADD_CHOOSE_APPS", "ACCESSIBILITY_BYPASS_ALLOW", "BYPASS_APPROVAL_OK"] {
            XCTAssertNotNil(table["vi"]?[key], key)
            XCTAssertNotNil(table["en"]?[key], key)
        }
    }
}

// MARK: - Steps

final class PermissionGuideFlowTests: VietnameseInterfaceTestCase {
    private let labels = PHTVSystemSettingsLabels.builtIn(language: .vietnamese, operatingSystemVersion: macOS(27, 3))

    func testMacOS273AsksForFourSteps() {
        let steps = PermissionGuideFlow.addWithOverride.steps(labels: labels, appName: "PHTV")
        XCTAssertEqual(steps.map(\.kind), [.addApp, .chooseOverride, .confirmItems, .authenticate])
        XCTAssertEqual(steps[0].title, "Bấm dấu + rồi chọn PHTV")
        XCTAssertTrue(steps[1].title.contains("Ghi đè biện pháp bảo vệ hệ thống"))
        XCTAssertTrue(steps[1].detail.contains("Chọn ứng dụng"))
        XCTAssertTrue(steps[2].detail.contains("Cho phép Ghi đè biện pháp bảo vệ hệ thống & ứng dụng"))
        XCTAssertNotNil(steps[2].reassurance)
    }

    /// The setup starts with a language picker; the steps come after it.
    @MainActor
    func testStepsFollowTheInterfaceLanguage() {
        let guide = PermissionGuideController(flow: .addWithOverride, labels: labels, appName: "PHTV")
        XCTAssertEqual(guide.steps[0].title, "Bấm dấu + rồi chọn PHTV")
        PHTVLocalization.setChoice(.fixed(.english))
        PHTVLocalization.refresh()
        XCTAssertEqual(guide.steps[0].title, "Click +, then choose PHTV")
    }

    func testEarlierVersionsKeepTheSwitch() {
        let steps = PermissionGuideFlow.listWithSwitch.steps(labels: labels, appName: "PHTV")
        XCTAssertEqual(steps.map(\.kind), [.turnOn, .authenticate])
        XCTAssertFalse(PHTVAccessibilityPermissionNaming.asksWhichAppsToControl(operatingSystemVersion: macOS(27, 2)))
        XCTAssertTrue(PHTVAccessibilityPermissionNaming.asksWhichAppsToControl(operatingSystemVersion: macOS(27, 3)))
        XCTAssertTrue(PHTVAccessibilityPermissionNaming.asksWhichAppsToControl(operatingSystemVersion: macOS(28, 0)))
    }

    func testStepFollowsSystemSettings() {
        let flow = PermissionGuideFlow.addWithOverride
        XCTAssertEqual(flow.stepIndex(for: .list), 0)
        XCTAssertEqual(flow.stepIndex(for: .addMenu), 0)
        XCTAssertEqual(flow.stepIndex(for: .chooseAccess), 1)
        XCTAssertEqual(flow.stepIndex(for: .review), 2)
        XCTAssertEqual(flow.stepIndex(for: .authentication), 3)
        XCTAssertNil(flow.stepIndex(for: .other))
        XCTAssertNil(flow.stepIndex(for: .closed))
        XCTAssertEqual(PermissionGuideFlow.listWithSwitch.stepIndex(for: .authentication), 1)
        XCTAssertEqual(flow.stepIndex(for: .appPicker), 0)
        XCTAssertEqual(PermissionGuideFlow.listWithSwitch.stepIndex(for: .appPicker), 0)
    }

    /// The + button opens a file window once PHTV dropped off its menu.
    func testFirstStepTellsAboutTheFileWindow() {
        let flow = PermissionGuideFlow.addWithOverride
        let steps = flow.steps(labels: labels, appName: "PHTV", picksFile: true)
        XCTAssertEqual(steps.map(\.kind), [.pickApp, .chooseOverride, .confirmItems, .authenticate])
        XCTAssertEqual(steps[0].title, "Chọn PHTV rồi bấm “Mở”")
        XCTAssertTrue(steps[0].detail.contains("thư mục Ứng dụng"))
        XCTAssertEqual(
            PermissionGuideFlow.listWithSwitch.steps(labels: labels, appName: "PHTV", picksFile: true).map(\.kind),
            [.turnOn, .authenticate]
        )
    }

    /// Every drawing has a pointer that goes somewhere.
    @MainActor
    func testEveryStepHasSomethingToShow() {
        for kind in PermissionGuideStep.Kind.allCases {
            let beats = PermissionGuideScene.beats(for: kind)
            XCTAssertFalse(beats.isEmpty, kind.rawValue)
            XCTAssertTrue(beats.indices.contains(PermissionGuideScene.restingBeat(for: kind)), kind.rawValue)
        }
    }
}

// MARK: - Windows

final class SystemSettingsWindowTrackerTests: XCTestCase {
    private typealias Tracker = PHTVSystemSettingsWindowTracker

    private let settings = Tracker.Window(ownerPID: 10, layer: 0, bounds: CGRect(x: 598, y: 330, width: 806, height: 625))
    private var centerX: CGFloat { settings.bounds.midX }

    private func sheet(_ width: CGFloat, _ height: CGFloat, pid: pid_t = 11, layer: Int = 0) -> Tracker.Window {
        Tracker.Window(ownerPID: pid, layer: layer, bounds: CGRect(x: centerX - width / 2, y: 420, width: width, height: height))
    }

    private func stage(_ windows: [Tracker.Window]) -> PHTVSystemSettingsStage {
        Tracker.resolve(windows: windows, settingsPIDs: [10], ignoredPIDs: [1, 60]).stage
    }

    /// Sizes measured on macOS 27.3.1.
    func testEachStepHasItsOwnWindow() {
        XCTAssertEqual(stage([settings]), .list)
        XCTAssertEqual(stage([sheet(538, 354), settings]), .chooseAccess)
        XCTAssertEqual(stage([sheet(538, 646), settings]), .review)
        XCTAssertEqual(stage([sheet(258, 353, pid: 12), sheet(538, 646), settings]), .authentication)
        let menu = Tracker.Window(
            ownerPID: 11,
            layer: Int(CGWindowLevelForKey(.popUpMenuWindow)),
            bounds: CGRect(x: 850, y: 560, width: 220, height: 146)
        )
        XCTAssertEqual(stage([menu, settings]), .addMenu)
    }

    /// Measured on macOS 27.3.1: an open panel of System Settings itself.
    func testWindowToChooseAnApp() {
        let level = Int(CGWindowLevelForKey(.modalPanelWindow))
        func panel(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, pid: pid_t = 10) -> Tracker.Window {
            Tracker.Window(ownerPID: pid, layer: level, bounds: CGRect(x: x, y: y, width: width, height: height))
        }
        XCTAssertEqual(stage([panel(400, 192, 880, 448), settings]), .appPicker)
        // Dragged to the far corner of the screen.
        XCTAssertEqual(stage([panel(0, 0, 640, 360), settings]), .appPicker)
        // An alert, or the open panel of another app.
        XCTAssertNotEqual(stage([panel(870, 500, 260, 180), settings]), .appPicker)
        XCTAssertNotEqual(stage([panel(400, 192, 880, 448, pid: 60), settings]), .appPicker)
        XCTAssertEqual(stage([settings, panel(400, 192, 880, 448)]), .list)
    }

    func testNoWindowMeansClosed() {
        XCTAssertEqual(stage([]), .closed)
        XCTAssertEqual(stage([Tracker.Window(ownerPID: 99, layer: 0, bounds: settings.bounds)]), .closed)
    }

    func testOtherAppsAndTheGuideItselfDoNotCount() {
        let browser = Tracker.Window(ownerPID: 50, layer: 0, bounds: CGRect(x: 700, y: 300, width: 500, height: 600))
        XCTAssertEqual(stage([browser, settings]), .list)
        let ownPanel = Tracker.Window(ownerPID: 1, layer: 3, bounds: CGRect(x: centerX - 150, y: 400, width: 300, height: 400))
        XCTAssertEqual(stage([ownPanel, settings]), .list)
        // Exactly as large as the warning and centred like it, but Notes.
        XCTAssertEqual(stage([sheet(538, 646, pid: 60), settings]), .list)
    }

    /// The + menu belongs to the pane's own process, not to System Settings.
    func testMenuOfThePaneAsMeasured() {
        let menu = Tracker.Window(
            ownerPID: 11,
            layer: Int(CGWindowLevelForKey(.popUpMenuWindow)),
            bounds: CGRect(x: 798, y: 543, width: 289, height: 267)
        )
        XCTAssertEqual(stage([menu, settings]), .addMenu)
    }

    func testWindowsBehindSystemSettingsAreIgnored() {
        XCTAssertEqual(stage([settings, sheet(538, 646)]), .list)
    }
}

// MARK: - "Recently Requested"

final class RecentPermissionRequestTests: XCTestCase {
    private let asked = Date(timeIntervalSinceReferenceDate: 0)

    func testMacOSDropsAnAppAfterEightMinutes() {
        let request = PHTVRecentPermissionRequest(requestedAt: asked)
        XCTAssertTrue(request.isListed(now: asked))
        XCTAssertTrue(request.isListed(now: asked.addingTimeInterval(7 * 60 + 59)))
        XCTAssertFalse(request.isListed(now: asked.addingTimeInterval(8 * 60)))
        XCTAssertFalse(PHTVRecentPermissionRequest().isListed(now: asked))
    }

    func testAsksAgainBeforeThat() {
        let request = PHTVRecentPermissionRequest(requestedAt: asked)
        XCTAssertFalse(request.needsRenewal(now: asked.addingTimeInterval(4 * 60)))
        XCTAssertTrue(request.needsRenewal(now: asked.addingTimeInterval(5 * 60)))
        XCTAssertTrue(PHTVRecentPermissionRequest().needsRenewal(now: asked))
        XCTAssertLessThan(PHTVRecentPermissionRequest.renewalAge, PHTVRecentPermissionRequest.lifetime)
    }
}

// MARK: - Guide beside the window

@MainActor
final class PermissionGuidePanelPlacementTests: XCTestCase {
    private let panel = NSSize(width: 340, height: 430)
    private let screen = NSRect(x: 0, y: 0, width: 1728, height: 1080)

    func testPrefersTheRightSide() {
        let settings = NSRect(x: 400, y: 200, width: 806, height: 625)
        let origin = PermissionGuidePanel.origin(panelSize: panel, settingsFrame: settings, visibleFrame: screen)
        XCTAssertEqual(origin.x, 1218)
        XCTAssertEqual(origin.y + panel.height, settings.maxY)
    }

    func testUsesTheLeftSideWhenTheRightIsTooNarrow() {
        let settings = NSRect(x: 598, y: 200, width: 806, height: 625)
        let origin = PermissionGuidePanel.origin(panelSize: panel, settingsFrame: settings, visibleFrame: screen)
        XCTAssertEqual(origin.x, 598 - 12 - 340)
    }

    func testStaysOnASmallScreen() {
        let small = NSRect(x: 0, y: 0, width: 1280, height: 750)
        let settings = NSRect(x: 237, y: 60, width: 806, height: 625)
        let origin = PermissionGuidePanel.origin(panelSize: panel, settingsFrame: settings, visibleFrame: small)
        XCTAssertGreaterThanOrEqual(origin.x, small.minX)
        XCTAssertLessThanOrEqual(origin.x + panel.width, small.maxX)
        XCTAssertGreaterThanOrEqual(origin.y, small.minY)
        XCTAssertLessThanOrEqual(origin.y + panel.height, small.maxY)
    }
}

// MARK: - Restart when macOS is slow to answer

final class PermissionGuideConfirmationTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func run(_ timeline: [(TimeInterval, PHTVSystemSettingsStage, Bool)]) -> [TimeInterval] {
        var confirmation = PermissionGuideConfirmation()
        return timeline.compactMap { second, stage, isGranted in
            confirmation.needsRelaunch(stage: stage, isGranted: isGranted, now: start.addingTimeInterval(second)) ? second : nil
        }
    }

    func testRestartsOnceWhenTheConfirmedPermissionNeverArrives() {
        let restarts = run([
            (0, .review, false), (1, .authentication, false), (3, .authentication, false),
            (3.3, .list, false), (6, .list, false), (8.4, .list, false), (12, .list, false),
        ])
        XCTAssertEqual(restarts, [8.4])
    }

    func testCancellingIsNotConfirming() {
        XCTAssertTrue(run([
            (0, .authentication, false), (1, .review, false), (4, .review, false), (4.3, .list, false), (30, .list, false),
        ]).isEmpty)
    }

    func testNothingToDoOnceGranted() {
        XCTAssertTrue(run([
            (0, .authentication, false), (0.3, .list, true), (9, .list, true),
        ]).isEmpty)
    }
}
