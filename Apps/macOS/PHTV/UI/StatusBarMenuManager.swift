//
//  StatusBarMenuManager.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//
//  Replaces SwiftUI MenuBarExtra to fix submenu hover behavior.
//  SwiftUI's Menu{} inside MenuBarExtra(.menu) does not expand on hover;
//  NSStatusItem + NSMenu gives native submenu behavior.
//

import AppKit
import Carbon

@MainActor
final class StatusBarMenuManager: NSObject, NSMenuDelegate {
    static let shared = StatusBarMenuManager()

    private var statusItem: NSStatusItem?
    private let iconCache = NSCache<NSString, NSImage>()
    private var notificationTasks: [Task<Void, Never>] = []
    private var didSetupIconObservers = false
    private var wakeRecoveryTask: Task<Void, Never>?
    private var isSuspendedForSystemTransition = false
    private var transitionGeneration: UInt64 = 0

    private var appState: AppState { AppState.shared }

    private override init() {
        super.init()
        iconCache.countLimit = 32
    }

    func setup() {
        guard !isSuspendedForSystemTransition else { return }

        if statusItem != nil {
            updateIcon()
            setupIconObserversIfNeeded()
            return
        }

        let menu = NSMenu()
        menu.delegate = self
        // A fixed-width item avoids the variable-length status-item scene
        // path that can crash while AppKit reconnects menu-bar scenes on
        // macOS 27 (NSSceneStatusItem/NSRemoteView).
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.menu = menu
        statusItem = item
        updateIcon()

        setupIconObserversIfNeeded()
    }

    /// Detach before AppKit tears down its menu-bar scene. Keeping lifecycle
    /// ownership in Swift avoids relying on private NSRemoteView hooks.
    func prepareForSystemTransition() {
        wakeRecoveryTask?.cancel()
        wakeRecoveryTask = nil
        transitionGeneration &+= 1
        isSuspendedForSystemTransition = true

        guard let item = statusItem else { return }
        statusItem = nil
        item.menu?.cancelTracking()
        item.menu?.delegate = nil
        item.menu = nil
        NSStatusBar.system.removeStatusItem(item)
    }

    /// Recreate only after the menu-bar scene has settled. The generation
    /// check prevents a stale wake callback from racing a newer sleep event.
    func recoverAfterSystemTransition() {
        wakeRecoveryTask?.cancel()
        let generation = transitionGeneration
        let delay = PHTVStatusItemRecoveryPolicy.delay()
        wakeRecoveryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: delay)
            guard let self,
                  !Task.isCancelled,
                  self.transitionGeneration == generation else { return }
            self.wakeRecoveryTask = nil
            self.isSuspendedForSystemTransition = false
            self.setup()
        }
    }

    var diagnosticState: String {
        if isSuspendedForSystemTransition {
            return "Đang chờ macOS khôi phục menu bar"
        }
        return statusItem == nil ? "Chưa khởi tạo" : "Swift lifecycle đang hoạt động"
    }

    private func setupIconObserversIfNeeded() {
        guard !didSetupIconObservers else { return }
        didSetupIconObservers = true

        let languageChangeNames: [NSNotification.Name] = [
            NotificationName.languageChangedFromSwiftUI,
            NotificationName.languageChangedFromBackend,
            NotificationName.languageChangedFromExcludedApp,
            NotificationName.languageChangedFromSmartSwitch,
            NotificationName.languageChangedFromObjC
        ]
        let names = languageChangeNames + [
            NotificationName.englishAppLockChanged,
            NotificationName.menuBarIconPreferenceChanged,
            NotificationName.menuBarIconSizeChanged,
            NotificationName.inputSourceChanged,
            NotificationName.secureInputAttentionChanged
        ]

        notificationTasks.forEach { $0.cancel() }
        notificationTasks = names.map { name in
            let isLanguageChange = languageChangeNames.contains(name)
            return Task { @MainActor [weak self] in
                for await notification in NotificationCenter.default.notifications(named: name) {
                    guard let self, !Task.isCancelled else { break }
                    let languageOverride = isLanguageChange
                        ? (notification.object as? NSNumber)?.intValue
                        : nil
                    self.updateIcon(languageOverride: languageOverride)
                }
            }
        }
    }

    // MARK: - Icon

    private func updateIcon(languageOverride: Int? = nil) {
        guard let button = statusItem?.button else { return }
        let size = resolvedIconSize()
        var image: NSImage?
        switch resolvedIconPresentation(languageOverride: languageOverride) {
        case .bundledAsset(let name):
            image = renderedIcon(named: name, size: size)
        case .currentInputSource(let fallbackAssetName):
            image = renderedCurrentInputSourceIcon(size: size)
                ?? renderedIcon(named: fallbackAssetName, size: size)
        }
        // A long Secure Input hold blocks typing in every app; show it on the
        // icon itself instead of waiting for the user to open the menu.
        let secureInput = PHTVSecureInputMonitor.shared
        if secureInput.needsAttention, let base = image {
            image = lockBadged(base, size: size)
        }
        button.image = image
        button.toolTip = secureInput.toolTip()
    }

    private func lockBadged(_ base: NSImage, size: CGFloat) -> NSImage {
        let badged = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            base.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
            let side = (rect.width * 0.58).rounded()
            let badge = NSRect(x: rect.maxX - side, y: rect.minY, width: side, height: side)
            // Clear a ring around the lock so it reads against the icon.
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            NSColor.black.setFill()
            NSBezierPath(ovalIn: badge.insetBy(dx: -1, dy: -1)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            let configuration = NSImage.SymbolConfiguration(pointSize: side * 0.78, weight: .bold)
            if let lock = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) {
                let lockSize = lock.size
                lock.draw(in: NSRect(
                    x: badge.midX - lockSize.width / 2,
                    y: badge.midY - lockSize.height / 2,
                    width: lockSize.width,
                    height: lockSize.height))
            }
            return true
        }
        badged.isTemplate = true
        return badged
    }

    private func resolvedIconPresentation(
        languageOverride: Int? = nil
    ) -> PHTVMenuBarIconPresentation {
        let appDelegate = AppDelegate.current()
        return PHTVMenuBarIconPolicy.presentation(
            isVietnameseEnabled: languageOverride.map { $0 != 0 } ?? appState.isEnabled,
            useVietnameseIcon: appState.useVietnameseMenubarIcon,
            isUsingNonLatinInputSource: appDelegate?.isInNonLatinInputSource ?? false,
            isEnglishLocked: PHTVManager.isEnglishLanguageLocked()
        )
    }

    private func resolvedIconSize() -> CGFloat {
        let minSize: CGFloat = 12
        let maxSize = max(minSize, NSStatusBar.system.thickness - 4)
        let requested = CGFloat(appState.menuBarIconSize)
        return min(max(requested, minSize), maxSize)
    }

    private func renderedIcon(named name: String, size: CGFloat) -> NSImage? {
        guard let base = NSImage(named: name)?.copy() as? NSImage else { return nil }
        return renderedTemplateIcon(base, cacheKey: "asset-\(name)", size: size)
    }

    private func renderedCurrentInputSourceIcon(size: CGFloat) -> NSImage? {
        guard let inputSource = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return nil
        }

        let sourceID =
            inputSourceProperty(inputSource, kTISPropertyInputSourceID) as? String
            ?? "unknown"
        let iconURL =
            inputSourceProperty(inputSource, kTISPropertyIconImageURL) as? URL
        guard let iconURL,
              let baseImage = NSImage(contentsOf: iconURL) else {
            return nil
        }

        return renderedTemplateIcon(
            baseImage,
            cacheKey: "input-source-\(sourceID)",
            size: size
        )
    }

    private func renderedTemplateIcon(
        _ base: NSImage,
        cacheKey: String,
        size: CGFloat
    ) -> NSImage {
        let key = "\(cacheKey)-\(Int((size * 10).rounded()))" as NSString
        if let cached = iconCache.object(forKey: key) { return cached }

        let target = NSSize(width: size, height: size)
        let result = NSImage(size: target)
        result.lockFocus()
        base.draw(in: NSRect(origin: .zero, size: target),
                  from: .zero, operation: .sourceOver, fraction: 1,
                  respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
        result.unlockFocus()
        result.isTemplate = true
        iconCache.setObject(result, forKey: key)
        return result
    }

    private func inputSourceProperty(
        _ inputSource: TISInputSource,
        _ key: CFString
    ) -> AnyObject? {
        guard let rawValue = TISGetInputSourceProperty(inputSource, key) else {
            return nil
        }
        return Unmanaged<AnyObject>.fromOpaque(rawValue).takeUnretainedValue()
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        populate(menu)
    }

    // MARK: - Menu Structure

    private func populate(_ menu: NSMenu) {
        addSecureInputWarningIfNeeded(to: menu)
        addLanguagePicker(to: menu)
        menu.addItem(.separator())

        menu.addItem(submenu("Bộ gõ", image: "keyboard.fill", build: buildBoGoMenu))
        menu.addItem(submenu("Tính năng", image: "star.fill", build: buildTinhNangMenu))
        menu.addItem(submenu("Tương thích", image: "wrench.and.screwdriver.fill", build: buildTuongThichMenu))
        menu.addItem(submenu("Hệ thống", image: "gearshape.fill", build: buildHeThongMenu))

        menu.addItem(.separator())

        menu.addItem(submenu("Công cụ", image: "hammer.fill", build: buildCongCuMenu))

        menu.addItem(.separator())

        menu.addItem(submenu("Các mục cài đặt", image: "slider.horizontal.3", build: buildSettingsMenu))

        let settingsItem = NSMenuItem(title: "Mở Cài đặt...", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = .command
        settingsItem.target = self
        settingsItem.image = sfImage("slider.horizontal.3")
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let version = PHTVBuildInfo.displayVersion
        let aboutItem = actionItem("Giới thiệu PHTV...", image: "info.circle", sel: #selector(openAbout))
        aboutItem.toolTip = "PHTV \(version)"
        menu.addItem(aboutItem)
        menu.addItem(submenu("Hỗ trợ", image: "questionmark.circle", build: buildSupportMenu))

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Thoát hoàn toàn PHTV", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = .command
        quitItem.target = self
        quitItem.image = sfImage("power")
        menu.addItem(quitItem)
    }

    /// macOS withholds keystrokes from input methods while Secure Event Input
    /// is on. Name the app holding it and offer what usually releases it.
    private func addSecureInputWarningIfNeeded(to menu: NSMenu) {
        let monitor = PHTVSecureInputMonitor.shared
        monitor.refresh()
        guard let warning = monitor.warning() else { return }

        let header = NSMenuItem(title: warning.title, action: nil, keyEquivalent: "")
        header.isEnabled = false
        header.image = sfImage("lock.fill")
        header.toolTip = "Khi Nhập liệu bảo mật bật, macOS chặn phím tới bộ gõ nên PHTV không thêm dấu được, khởi động lại PHTV cũng vậy. Thoát ứng dụng đang giữ chế độ này là cách chắc chắn để gõ lại."
        menu.addItem(header)

        if let pid = warning.quitTargetPID, let name = warning.quitTargetName,
           NSRunningApplication(processIdentifier: pid) != nil {
            let item = NSMenuItem(
                title: "Thoát \(name)",
                action: #selector(quitSecureInputHolder(_:)),
                keyEquivalent: "")
            item.target = self
            item.representedObject = NSNumber(value: pid)
            item.indentationLevel = 1
            menu.addItem(item)
        }

        if let pid = warning.switchTargetPID, let name = warning.switchTargetName,
           NSRunningApplication(processIdentifier: pid)?.bundleURL != nil {
            let item = NSMenuItem(
                title: "Chuyển qua \(name) rồi quay lại",
                action: #selector(bounceSecureInputHolder(_:)),
                keyEquivalent: "")
            item.target = self
            item.representedObject = NSNumber(value: pid)
            item.indentationLevel = 1
            menu.addItem(item)
        }

        let hint = NSMenuItem(title: warning.hint, action: nil, keyEquivalent: "")
        hint.isEnabled = false
        hint.indentationLevel = 1
        menu.addItem(hint)
        menu.addItem(.separator())
    }

    /// Quits the app holding Secure Input, as ⌘Q would: it may ask to save
    /// or confirm. Its hold ends when it exits.
    @objc private func quitSecureInputHolder(_ sender: NSMenuItem) {
        guard let pid = (sender.representedObject as? NSNumber)?.int32Value,
              let holder = NSRunningApplication(processIdentifier: pid) else { return }
        PHTVPublicLog.secureInput.notice(
            "[SecureInput] menu: quitting \(holder.localizedName ?? "holder", privacy: .public) (pid \(pid, privacy: .public))")
        holder.terminate()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            PHTVSecureInputMonitor.shared.refresh()
        }
    }

    /// Chromium-based apps often drop a stuck hold when they come to the front.
    /// Bring the holder forward, then return to the app the user was in.
    @objc private func bounceSecureInputHolder(_ sender: NSMenuItem) {
        guard let pid = (sender.representedObject as? NSNumber)?.int32Value,
              let holder = NSRunningApplication(processIdentifier: pid),
              let holderURL = holder.bundleURL else { return }
        let previousURL = NSWorkspace.shared.frontmostApplication
            .flatMap { $0.processIdentifier == pid ? nil : $0.bundleURL }
        PHTVPublicLog.secureInput.notice(
            "[SecureInput] menu: bringing \(holder.localizedName ?? "holder", privacy: .public) (pid \(pid, privacy: .public)) forward and back")

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.addsToRecentItems = false
        NSWorkspace.shared.openApplication(at: holderURL, configuration: configuration) { _, _ in
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1200))
                if let previousURL {
                    let back = NSWorkspace.OpenConfiguration()
                    back.activates = true
                    back.addsToRecentItems = false
                    NSWorkspace.shared.openApplication(at: previousURL, configuration: back) { _, _ in }
                }
                try? await Task.sleep(for: .seconds(1))
                PHTVSecureInputMonitor.shared.refresh()
            }
        }
    }

    private func addLanguagePicker(to menu: NSMenu) {
        let isEnglishLocked = PHTVManager.isEnglishLanguageLocked()
        let hotkey = HotkeyFormatter.switchHotkeyString(
            control: appState.switchKeyControl,
            option: appState.switchKeyOption,
            shift: appState.switchKeyShift,
            command: appState.switchKeyCommand,
            fn: appState.switchKeyFn,
            keyCode: appState.switchKeyCode,
            keyName: appState.switchKeyName
        )
        let header = NSMenuItem(title: "Chế độ gõ (\(hotkey))", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        if isEnglishLocked {
            let lockItem = NSMenuItem(
                title: "Đang khóa tiếng Anh trong ứng dụng này",
                action: nil,
                keyEquivalent: ""
            )
            lockItem.image = sfImage("lock.fill")
            lockItem.isEnabled = false
            menu.addItem(lockItem)
        }

        let vietnameseItem = radioItem(
            "Tiếng Việt",
            image: "v.circle",
            on: !isEnglishLocked && appState.isEnabled,
            sel: #selector(setVietnamese)
        )
        vietnameseItem.isEnabled = !isEnglishLocked
        menu.addItem(vietnameseItem)
        menu.addItem(
            radioItem(
                "Tiếng Anh",
                image: "e.circle",
                on: isEnglishLocked || !appState.isEnabled,
                sel: #selector(setEnglish)
            )
        )
    }

    // MARK: - Submenu Builders

    private func buildBoGoMenu() -> NSMenu {
        let m = NSMenu()

        sectionHeader("Phương pháp gõ", in: m)
        for method in InputMethod.allCases {
            m.addItem(closureRadio(method.displayName, on: appState.inputMethod == method) {
                AppState.shared.inputMethod = method
            })
        }

        m.addItem(.separator())

        sectionHeader("Bảng mã", in: m)
        for table in CodeTable.allCases {
            m.addItem(closureRadio(table.displayName, on: appState.codeTable == table) {
                AppState.shared.codeTable = table
            })
        }

        m.addItem(.separator())

        sectionHeader("Tùy chọn nhập", in: m)
        m.addItem(closureToggle("Gõ nhanh Telex", image: "hare", on: appState.quickTelex) {
            AppState.shared.quickTelex.toggle()
        })
        m.addItem(closureToggle("Viết hoa đầu câu", image: "textformat.size.larger", on: appState.upperCaseFirstChar) {
            AppState.shared.upperCaseFirstChar.toggle()
        })
        m.addItem(closureToggle("Phụ âm tùy chỉnh", image: "character.cursor.ibeam", on: appState.allowConsonantZFWJ) {
            AppState.shared.allowConsonantZFWJ.toggle()
        })
        m.addItem(closureToggle("Phụ âm đầu nhanh", image: "arrow.right.to.line", on: appState.quickStartConsonant) {
            AppState.shared.quickStartConsonant.toggle()
        })
        m.addItem(closureToggle("Phụ âm cuối nhanh", image: "arrow.left.to.line", on: appState.quickEndConsonant) {
            AppState.shared.quickEndConsonant.toggle()
        })

        m.addItem(.separator())

        sectionHeader("Chính tả", in: m)
        m.addItem(closureToggle("Kiểm tra chính tả", image: "textformat.abc.dottedunderline", on: appState.checkSpelling) {
            AppState.shared.checkSpelling.toggle()
        })
        m.addItem(closureToggle("Chính tả mới (oà, uý)", image: "textformat.abc", on: appState.useModernOrthography) {
            AppState.shared.useModernOrthography.toggle()
        })

        return m
    }

    private func buildTinhNangMenu() -> NSMenu {
        let m = NSMenu()

        sectionHeader("Khôi phục", in: m)
        m.addItem(closureToggle("Tự động khôi phục từ", image: "character.bubble", on: appState.autoRestoreEnglishWord) {
            AppState.shared.autoRestoreEnglishWord.toggle()
        })

        m.addItem(.separator())

        sectionHeader("Gõ tắt", in: m)
        m.addItem(closureToggle("Bật gõ tắt", image: "text.badge.plus", on: appState.useMacro) {
            AppState.shared.useMacro.toggle()
        })
        m.addItem(closureToggle("Gõ tắt khi ở chế độ Anh", image: "character.book.closed", on: appState.useMacroInEnglishMode) {
            AppState.shared.useMacroInEnglishMode.toggle()
        })
        m.addItem(closureToggle("Tự động viết hoa macro", image: "textformat.size", on: appState.autoCapsMacro) {
            AppState.shared.autoCapsMacro.toggle()
        })

        m.addItem(.separator())

        sectionHeader("Clipboard", in: m)
        m.addItem(closureToggle("Ghi lại lịch sử", image: "clock.arrow.circlepath", on: appState.enableClipboardHistory) {
            AppState.shared.enableClipboardHistory.toggle()
        })

        m.addItem(closureToggle("Bỏ qua nội dung nhạy cảm", image: "lock.shield", on: appState.skipSensitiveClipboardContent) {
            AppState.shared.skipSensitiveClipboardContent.toggle()
        })

        m.addItem(.separator())

        sectionHeader("Chuyển đổi thông minh", in: m)
        m.addItem(closureToggle("Chuyển thông minh theo ứng dụng", image: "brain", on: appState.useSmartSwitchKey) {
            AppState.shared.useSmartSwitchKey.toggle()
        })
        m.addItem(closureToggle("Nhớ bảng mã theo ứng dụng", image: "memories", on: appState.rememberCode) {
            AppState.shared.rememberCode.toggle()
        })

        m.addItem(.separator())

        sectionHeader("Tạm dừng & phục hồi", in: m)
        m.addItem(closureToggle("Khôi phục khi nhấn \(appState.restoreKey.symbol)", image: "escape", on: appState.restoreOnEscape) {
            AppState.shared.restoreOnEscape.toggle()
        })
        m.addItem(closureToggle("Tạm dừng khi giữ \(appState.pauseKeyName)", image: "pause.circle", on: appState.pauseKeyEnabled) {
            AppState.shared.pauseKeyEnabled.toggle()
        })

        return m
    }

    private func buildTuongThichMenu() -> NSMenu {
        let m = NSMenu()
        m.addItem(closureToggle("Gửi phím từng bước", image: "arrow.down.to.line.compact", on: appState.sendKeyStepByStep) {
            AppState.shared.sendKeyStepByStep.toggle()
        })
        m.addItem(closureToggle("Tương thích layout", image: "keyboard.badge.ellipsis", on: appState.performLayoutCompat) {
            AppState.shared.performLayoutCompat.toggle()
        })
        return m
    }

    private func buildHeThongMenu() -> NSMenu {
        let m = NSMenu()
        m.addItem(closureToggle("Khởi động cùng máy", image: "power.circle", on: appState.runOnStartup) {
            AppState.shared.runOnStartup.toggle()
        })
        m.addItem(closureToggle("Hiện icon trên Dock", image: "dock.rectangle", on: appState.showIconOnDock) {
            AppState.shared.showIconOnDock.toggle()
        })
        m.addItem(closureToggle("Âm thanh khi chuyển chế độ", image: "speaker.wave.2", on: appState.beepOnModeSwitch) {
            AppState.shared.beepOnModeSwitch.toggle()
        })

        m.addItem(.separator())

        switch appState.typingRuntimeHealth.phase {
        case .ready:
            let item = NSMenuItem(title: "Đã cấp quyền nhập liệu", action: nil, keyEquivalent: "")
            item.image = sfImage("checkmark.shield")
            item.isEnabled = false
            m.addItem(item)
        case .relaunchPending:
            let item = NSMenuItem(title: "Đang tự khởi động lại để nhận quyền", action: nil, keyEquivalent: "")
            item.image = sfImage("arrow.clockwise.circle")
            item.isEnabled = false
            m.addItem(item)
        case .waitingForEventTap:
            let item = NSMenuItem(title: "Đã cấp đủ quyền, đang khởi tạo", action: nil, keyEquivalent: "")
            item.image = sfImage("clock.badge.exclamationmark")
            item.isEnabled = false
            m.addItem(item)
        case .accessibilityRequired:
            m.addItem(actionItem("Cần cấp quyền \(PHTVAccessibilityPermissionNaming.displayName)", image: "exclamationmark.shield", sel: #selector(openAccessibilityPrefs)))
        }

        if appState.typingRuntimeHealth.phase != .accessibilityRequired {
            let refresh = closureAction("Làm mới bộ gõ", image: "arrow.triangle.2.circlepath") {
                Task { @MainActor in
                    PHTVEventTapService.rebuildTap(reason: "menu")
                }
            }
            refresh.toolTip = "Khởi tạo lại phần nhận phím của PHTV mà không cần thoát ứng dụng."
            m.addItem(refresh)
        }

        return m
    }

    private func buildCongCuMenu() -> NSMenu {
        let m = NSMenu()

        m.addItem(closureAction("Mở PHTV Picker", image: "face.smiling") {
            EmojiHotkeyBridge.openEmojiPicker()
        })
        m.addItem(closureAction("Mở Clipboard", image: "doc.on.clipboard") {
            ClipboardHistoryManager.shared.show()
        })
        m.addItem(closureAction("Quản lý gõ tắt...", image: "text.badge.plus") {
            self.openSettingsTab(.macro)
        })
        m.addItem(.separator())

        sectionHeader("Chuyển nhanh Clipboard", in: m)
        m.addItem(closureAction("TCVN3 → Unicode", image: "arrow.right") { self.quickConvert(from: 1, to: 0) })
        m.addItem(closureAction("VNI → Unicode", image: "arrow.right") { self.quickConvert(from: 2, to: 0) })
        m.addItem(closureAction("Unicode → TCVN3", image: "arrow.right") { self.quickConvert(from: 0, to: 1) })
        m.addItem(closureAction("Tổ hợp → Unicode", image: "arrow.right") { self.quickConvert(from: 3, to: 0) })

        m.addItem(.separator())
        m.addItem(actionItem("Chuyển đổi bảng mã...", image: "arrow.triangle.2.circlepath", sel: #selector(openConvertTool)))
        m.addItem(actionItem("Lau bàn phím...", image: "keyboard.badge.eye", sel: #selector(openKeyboardCleaning)))

        if PHTVKeyboardCleaningService.isCleaningActive() {
            m.addItem(actionItem("Dừng lau bàn phím", image: "stop.circle", sel: #selector(stopKeyboardCleaning)))
        }

        return m
    }

    private func buildSupportMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(actionItem("Hướng dẫn sử dụng", image: "book", sel: #selector(openHelp)))
        menu.addItem(closureAction("Báo lỗi...", image: "ladybug") { self.openSettingsTab(.bugReport) })
        menu.addItem(actionItem("Ủng hộ PHTV...", image: "heart", sel: #selector(openDonate)))
        menu.addItem(.separator())
        menu.addItem(actionItem("Kiểm tra cập nhật...", image: "arrow.down.circle", sel: #selector(checkUpdates)))
        return menu
    }

    private func buildSettingsMenu() -> NSMenu {
        let menu = NSMenu()
        for (index, section) in SettingsTabSection.allCases.enumerated() {
            if index > 0 { menu.addItem(.separator()) }
            sectionHeader(section.title, in: menu)
            for tab in section.tabs {
                menu.addItem(closureAction(tab.title + "...", image: tab.iconName) {
                    self.openSettingsTab(tab)
                })
            }
        }
        return menu
    }

    // MARK: - Item Factories

    private func submenu(_ title: String, image: String, build: () -> NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.image = sfImage(image)
        item.submenu = build()
        return item
    }

    private func actionItem(_ title: String, image: String? = nil, sel: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        item.target = self
        if let image { item.image = sfImage(image) }
        return item
    }

    private func radioItem(_ title: String, image: String? = nil, on: Bool, sel: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        if let image { item.image = sfImage(image) }
        return item
    }

    private func closureToggle(_ title: String, image: String? = nil, on: Bool, handler: @escaping () -> Void) -> NSMenuItem {
        let item = MenuCallbackItem(title: title, handler: handler)
        item.state = on ? .on : .off
        if let image { item.image = sfImage(image) }
        return item
    }

    private func closureRadio(_ title: String, image: String? = nil, on: Bool, handler: @escaping () -> Void) -> NSMenuItem {
        let item = MenuCallbackItem(title: title, handler: handler)
        item.state = on ? .on : .off
        if let image { item.image = sfImage(image) }
        return item
    }

    private func closureAction(_ title: String, image: String? = nil, handler: @escaping () -> Void) -> NSMenuItem {
        let item = MenuCallbackItem(title: title, handler: handler)
        if let image { item.image = sfImage(image) }
        return item
    }

    private func sectionHeader(_ title: String, in menu: NSMenu) {
        if #available(macOS 14, *) {
            menu.addItem(.sectionHeader(title: title))
        } else {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
    }

    private func sfImage(_ name: String) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)
    }

    // MARK: - Actions

    @objc private func setVietnamese() {
        guard !PHTVManager.isEnglishLanguageLocked() else {
            updateIcon(languageOverride: 0)
            return
        }
        AppDelegate.current()?.rememberExplicitLanguageChoiceDuringNonLatinInput(1)
        AppState.shared.isEnabled = true
        updateIcon(languageOverride: 1)
    }

    @objc private func setEnglish() {
        AppDelegate.current()?.rememberExplicitLanguageChoiceDuringNonLatinInput(0)
        AppState.shared.isEnabled = false
        updateIcon(languageOverride: 0)
    }

    @objc private func openSettings() {
        SettingsWindowOpener.requestOpenWindow()
    }

    private func openSettingsTab(_ tab: SettingsTab) {
        SettingsWindowOpener.requestOpenWindow(tab: tab)
    }

    @objc private func openAbout() {
        openSettingsTab(.about)
    }

    @objc private func openDonate() {
        SettingsWindowOpener.requestDonatePopover()
    }

    @objc private func openHelp() {
        guard let url = URL(string: "https://phamhungtien.com/PHTV/") else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func checkUpdates() {
        NotificationCenter.default.post(name: NotificationName.sparkleManualCheck, object: nil)
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }

    @objc private func openAccessibilityPrefs() {
        // Full guided flow: settings window + onboarding at the permission
        // step + the matching System Settings pane.
        AppDelegate.current()?.askPermission()
    }

    @objc private func openConvertTool() {
        SettingsWindowOpener.requestConvertTool()
    }

    @objc private func openKeyboardCleaning() {
        openSettingsTab(.keyboardCleaning)
    }

    @objc private func stopKeyboardCleaning() {
        PHTVKeyboardCleaningService.stopCleaning()
    }

    private func quickConvert(from source: Int, to target: Int) {
        if PHTVConvertToolTextConversionService.quickConvertClipboard(
            fromCode: Int32(source),
            toCode: Int32(target)
        ) {
            NSSound.beep()
        }
    }
}

// MARK: - MenuCallbackItem

/// NSMenuItem subclass that stores and invokes a closure when selected.
/// NSMenuItem does NOT retain its target, so target = self is safe here.
private final class MenuCallbackItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(invoke), keyEquivalent: "")
        self.target = self
    }

    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func invoke() {
        handler()
    }
}
