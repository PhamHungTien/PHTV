import XCTest
@testable import PHTV

/// What follows the user from one app, keyboard or launch to the next.
final class TypingContextChangeTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "com.phamhungtien.phtv.tests.temporary-settings"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// PHTV was updated, or the Mac restarted, while an "always English" app
    /// was in front: the next launch must not stay in English.
    func testOwnLanguageComesBackAfterARelaunchInAnEnglishApp() {
        defaults.set(1, forKey: UserDefaultsKey.inputMethod)
        PHTVTemporarySettings.set(0, forKey: UserDefaultsKey.inputMethod, defaults: defaults)
        PHTVTemporarySettings.set(0, forKey: UserDefaultsKey.inputMethod, defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: UserDefaultsKey.inputMethod), 0)

        PHTVTemporarySettings.restoreOwnValues(defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: UserDefaultsKey.inputMethod), 1)
        XCTAssertNil(defaults.object(forKey: UserDefaultsKey.inputMethodBeforeRule))
    }

    func testAChoiceOfTheUserReplacesTheRememberedOne() {
        defaults.set(1, forKey: UserDefaultsKey.inputMethod)
        PHTVTemporarySettings.set(0, forKey: UserDefaultsKey.inputMethod, defaults: defaults)
        defaults.set(0, forKey: UserDefaultsKey.inputMethod)
        PHTVTemporarySettings.end(forKey: UserDefaultsKey.inputMethod, defaults: defaults)

        PHTVTemporarySettings.restoreOwnValues(defaults: defaults)
        XCTAssertEqual(defaults.integer(forKey: UserDefaultsKey.inputMethod), 0)
    }

    func testStepByStepTypingOfOneAppDoesNotStayOn() {
        defaults.set(false, forKey: UserDefaultsKey.sendKeyStepByStep)
        PHTVTemporarySettings.set(1, forKey: UserDefaultsKey.sendKeyStepByStep, defaults: defaults)
        XCTAssertTrue(defaults.bool(forKey: UserDefaultsKey.sendKeyStepByStep))
        PHTVTemporarySettings.restoreOwnValues(defaults: defaults)
        XCTAssertFalse(defaults.bool(forKey: UserDefaultsKey.sendKeyStepByStep))
    }

    /// The app asks for English, and so does the keyboard the user switched to
    /// inside it. Vietnamese waits until neither does.
    @MainActor
    func testVietnameseWaitsForALatinKeyboardAfterAnEnglishApp() {
        // Tests that ran before may have replaced the delegate and let it go.
        let app = AppDelegate.current() ?? AppDelegate()
        let language = PHTVManager.currentLanguage()
        defer {
            app.isInExcludedApp = false
            app.isInNonLatinInputSource = false
            app.savedLanguageBeforeExclusion = 0
            app.savedLanguageBeforeNonLatin = 0
            app.previousBundleIdentifier = nil
            PHTVManager.setCurrentLanguage(language)
        }
        PHTVManager.setCurrentLanguage(0)
        app.isInExcludedApp = true
        app.savedLanguageBeforeExclusion = 1
        app.isInNonLatinInputSource = true
        app.savedLanguageBeforeNonLatin = 0

        app.checkExcludedApp("com.example.notes")
        XCTAssertFalse(app.isInExcludedApp)
        XCTAssertEqual(PHTVManager.currentLanguage(), 0)
        XCTAssertEqual(app.savedLanguageBeforeNonLatin, 1)

        app.isInNonLatinInputSource = false
        app.isInExcludedApp = true
        app.previousBundleIdentifier = nil
        app.checkExcludedApp("com.example.notes")
        XCTAssertEqual(PHTVManager.currentLanguage(), 1)
    }

    /// Settings are read back whenever one of them changes, so what the engine
    /// uses and what is saved must agree at once.
    @MainActor
    func testRememberedStateIsSavedTogetherWithTheChange() {
        let defaults = UserDefaults.standard
        let before = (PHTVManager.currentLanguage(), PHTVManager.currentCodeTable())
        let saved = [UserDefaultsKey.inputMethod, UserDefaultsKey.codeTable].map { ($0, defaults.object(forKey: $0)) }
        defer {
            PHTVManager.setCurrentLanguage(before.0)
            PHTVManager.setCurrentCodeTable(before.1)
            saved.forEach { defaults.set($0.1, forKey: $0.0) }
        }
        PHTVSmartSwitchRuntimeService.updateAppState(forBundleId: "com.example.legacy", language: 0, codeTable: 1)

        func openApp(rememberLanguage: Int32) {
            PHTVManager.setCurrentLanguage(1)
            PHTVManager.setCurrentCodeTable(0)
            defaults.set(1, forKey: UserDefaultsKey.inputMethod)
            defaults.set(0, forKey: UserDefaultsKey.codeTable)
            PHTVSmartSwitchBridgeService.handleActiveAppChanged(
                forBundleId: "com.example.legacy", useSmartSwitchKey: rememberLanguage, rememberCode: 1,
                currentLanguage: 1, currentCodeTable: 0)
            XCTAssertEqual(defaults.integer(forKey: UserDefaultsKey.inputMethod), Int(PHTVManager.currentLanguage()))
            XCTAssertEqual(defaults.integer(forKey: UserDefaultsKey.codeTable), Int(PHTVManager.currentCodeTable()))
        }
        openApp(rememberLanguage: 1)
        XCTAssertEqual(PHTVManager.currentLanguage(), 0)
        XCTAssertEqual(PHTVManager.currentCodeTable(), 1)
        openApp(rememberLanguage: 0)
        XCTAssertEqual(PHTVManager.currentLanguage(), 1, "only the code table is to be remembered")
        XCTAssertEqual(PHTVManager.currentCodeTable(), 1)
    }

    // MARK: - Threads

    /// A time stamp of another thread can be newer than the clock read here.
    func testATimeStampFromAnotherThreadIsNotAnOverflow() {
        XCTAssertEqual(PHTVTimingService.elapsedMs(from: 5, to: 4), 0)
        XCTAssertEqual(PHTVTimingService.elapsedMs(from: 5, to: 5), 0)
    }

    /// The key thread, the main thread and mouse clicks share these caches.
    func testFocusCachesSurviveSeveralThreads() {
        DispatchQueue.concurrentPerform(iterations: 40_000) { index in
            switch index % 4 {
            case 0: PHTVCacheStateService.updateSpotlightCache(false, pid: 1, bundleId: "com.example.a")
            case 1: _ = PHTVCacheStateService.invalidateSpotlightCache(dedupWindowMs: 0)
            case 2: PHTVAppContextService.updateFrontmostBundleCache("com.example.a")
            default:
                _ = PHTVAppContextService.focusedBundleId(skippingAccessibility: true, cacheDurationMs: 150)
                _ = PHTVAppContextService.focusedBundleId(skippingAccessibility: false, cacheDurationMs: .max)
            }
        }
        _ = PHTVCacheStateService.invalidateSpotlightCache(dedupWindowMs: 0)
        PHTVAppContextService.invalidateFrontmostBundleCache()
    }

    // MARK: - Keys

    func testANewKeyTargetStartsANewWord() {
        _ = PHTVEventCallbackService.keysGoElsewhere(501)
        XCTAssertFalse(PHTVEventCallbackService.keysGoElsewhere(501))
        XCTAssertFalse(PHTVEventCallbackService.keysGoElsewhere(0), "an event that names no process says nothing")
        XCTAssertTrue(PHTVEventCallbackService.keysGoElsewhere(502))
        XCTAssertFalse(PHTVEventCallbackService.keysGoElsewhere(502))
    }

    func testKeysThatAlternateBetweenTwoProcessesStayOneWord() {
        let second = PHTVTimingService.microsecondsToMachTime(1_000_000)
        var now = mach_absolute_time()
        _ = PHTVEventCallbackService.keysGoElsewhere(601, now: now)
        now += second / 5
        XCTAssertTrue(PHTVEventCallbackService.keysGoElsewhere(602, now: now))
        for index in 0..<6 {
            now += second / 5
            XCTAssertFalse(PHTVEventCallbackService.keysGoElsewhere(index.isMultiple(of: 2) ? 601 : 602, now: now))
        }
        now += second * 2
        XCTAssertTrue(PHTVEventCallbackService.keysGoElsewhere(601, now: now), "back in the first app, later")
    }
}
