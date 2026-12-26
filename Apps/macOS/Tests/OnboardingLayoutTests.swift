//
//  OnboardingLayoutTests.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import SwiftUI
import XCTest
@testable import PHTV

/// The setup is a window of one size. Whatever a step shows, the title and the
/// buttons stay whole, and nobody has to scroll to read it.
@MainActor
final class OnboardingLayoutTests: XCTestCase {
    private let size = NSSize(width: OnboardingStyle.cardWidth, height: OnboardingStyle.cardHeight)

    override func tearDown() async throws {
        PHTVLocalization.setChoice(.fixed(.vietnamese))
        PHTVLocalization.refresh()
        try await super.tearDown()
    }

    private func use(_ language: PHTVInterfaceLanguage) {
        PHTVLocalization.setChoice(.fixed(language))
        PHTVLocalization.refresh()
    }

    private func scrollView(in view: some View, size: NSSize) throws -> NSScrollView {
        let hosting = NSHostingView(rootView: AnyView(view.environment(AppState.shared)))
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()
        func find(_ view: NSView) -> NSScrollView? {
            if let scrollView = view as? NSScrollView { return scrollView }
            return view.subviews.lazy.compactMap(find).first
        }
        return try XCTUnwrap(find(hosting))
    }

    /// What a step gets between the title and the buttons.
    private func room() throws -> NSSize {
        try scrollView(in: OnboardingView(onDismiss: {}), size: size).frame.size
    }

    /// Points of the step that do not fit.
    private func overflow(of step: some View, in room: NSSize) -> CGFloat {
        let content = step
            .padding(OnboardingStyle.stepInsets)
            .frame(width: room.width)
            .environment(AppState.shared)
        return NSHostingView(rootView: content).fittingSize.height - room.height
    }

    func testTheTitleAndTheButtonsKeepTheirHeight() throws {
        let room = try room()
        XCTAssertEqual(room.width, size.width, accuracy: 0.5)
        // The title takes about 60 points and the buttons 61.
        XCTAssertEqual(room.height, 440, accuracy: 15)
        // A step far too tall gets the same room, so it can't push them out.
        let tall = OnboardingStepArea { Color.clear.frame(height: 900) }
        XCTAssertEqual(try scrollView(in: tall, size: room).frame.height, room.height, accuracy: 0.5)
        XCTAssertEqual(overflow(of: Color.clear.frame(height: 900), in: room), 920 - room.height, accuracy: 0.5)
    }

    func testEveryStepFitsInBothLanguages() throws {
        let room = try room()
        for language in PHTVInterfaceLanguage.allCases {
            use(language)
            XCTAssertLessThanOrEqual(overflow(of: WelcomeStepView(), in: room), 0.5, "welcome \(language)")
            XCTAssertLessThanOrEqual(overflow(of: TypingStepView(), in: room), 0.5, "typing \(language)")
            XCTAssertLessThanOrEqual(overflow(of: MacTextSettingsStepView(), in: room), 0.5, "macOS text \(language)")
            XCTAssertLessThanOrEqual(overflow(of: CompletionStepView(), in: room), 0.5, "done \(language)")
        }
    }

    /// The step with the most to say, in every state it can be in.
    func testThePermissionStepFitsInEveryState() throws {
        let room = try room()
        let phases: [PermissionGuideController.Phase] = [.guiding, .chosenAppsOnly, .starting, .ready]
        for language in PHTVInterfaceLanguage.allCases {
            use(language)
            let macOS273 = OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0)
            let labels = PHTVSystemSettingsLabels.builtIn(language: language, operatingSystemVersion: macOS273)
            for flow in [PermissionGuideFlow.addWithOverride, .listWithSwitch] {
                for appName in ["PHTV", "PHTV Keyboard"] {
                    let guide = PermissionGuideController(flow: flow, labels: labels, appName: appName)
                    for phase in phases {
                        for step in guide.steps.indices {
                            for picksFile in [false, true] {
                                guide.showForTesting(step: step, phase: phase, picksFile: picksFile)
                                let view = PermissionStepView(guide: guide, shownStep: step)
                                XCTAssertLessThanOrEqual(
                                    overflow(of: view, in: room), 0.5,
                                    "\(language) \(flow) \(appName) \(phase) step \(step + 1) file \(picksFile)"
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}
