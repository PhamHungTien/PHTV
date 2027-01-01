//
//  PHTVAppDetectionService.swift
//  PHTV
//
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

/// Bundle ids compare in lower case, and an app's Setapp edition (Setapp
/// requires the "-setapp" suffix, as in com.slidepad.slidepad-setapp) counts
/// as the same app as its direct download.
enum PHTVBundleIdMatching {
    static let setappSuffix = "-setapp"

    static func canonical(_ bundleId: String?) -> String? {
        guard let trimmed = bundleId?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        let lowercased = trimmed.lowercased()
        if lowercased.hasSuffix(setappSuffix), lowercased.count > setappSuffix.count {
            return String(lowercased.dropLast(setappSuffix.count))
        }
        return lowercased
    }
}

private struct BundlePatternSet {
    let exact: Set<String>
    let wildcardPrefixes: [String]

    init(_ patterns: [String]) {
        var exact = Set<String>()
        var wildcardPrefixes: [String] = []

        for pattern in patterns {
            let normalized = pattern.lowercased()
            if normalized.hasSuffix("*") {
                wildcardPrefixes.append(String(normalized.dropLast()))
            } else {
                exact.insert(normalized)
            }
        }

        self.exact = exact
        self.wildcardPrefixes = wildcardPrefixes
    }

    func contains(_ bundleId: String?) -> Bool {
        guard let normalizedBundleId = Self.normalizeBundleId(bundleId) else {
            return false
        }
        if exact.contains(normalizedBundleId) {
            return true
        }
        for prefix in wildcardPrefixes where normalizedBundleId.hasPrefix(prefix) {
            return true
        }
        return false
    }

    private static func normalizeBundleId(_ bundleId: String?) -> String? {
        PHTVBundleIdMatching.canonical(bundleId)
    }
}

/// Which app is which. Everything here follows from the bundle id alone;
/// `PHTVCompatibilityProfileResolver` remembers the answers for each app.
enum PHTVAppDetectionService {
    private static let niceSpaceApps = BundlePatternSet([
        "com.sublimetext.3",
        "com.sublimetext.2"
    ])

    private static let safariApps = BundlePatternSet([
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview",
        "com.apple.Safari.WebApp.*"
    ])

    private static let unicodeCompoundApps = BundlePatternSet([
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview",
        "com.apple.Safari.WebApp.*",
        "com.apple.mail",
        "com.google.Chrome",
        "com.brave.Browser",
        "com.microsoft.edgemac",
        "com.microsoft.edgemac.Dev",
        "com.microsoft.edgemac.Beta",
        "com.microsoft.Edge",
        "com.microsoft.Edge.Dev",
        "com.openai.atlas",
        "com.openai.atlas.beta",
        "com.thebrowser.Browser",
        "company.thebrowser.Browser",
        "company.thebrowser.dia",
        "org.chromium.Chromium",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "com.qoder.ide",
        "notion.id",
        "com.google.Chrome.app.*",
        "com.brave.Browser.app.*",
        "com.microsoft.edgemac.app.*",
        "com.microsoft.edgemac.Dev.app.*",
        "com.microsoft.edgemac.Beta.app.*",
        "com.microsoft.Edge.app.*",
        "com.microsoft.Edge.Dev.app.*",
        "com.openai.atlas.app.*",
        "com.openai.atlas.beta.app.*",
        "com.thebrowser.Browser.app.*",
        "company.thebrowser.Browser.app.*",
        "company.thebrowser.dia.app.*",
        "org.chromium.Chromium.app.*",
        "com.vivaldi.Vivaldi.app.*",
        "com.operasoftware.Opera.app.*",
        "net.imput.helium",
        "net.imput.helium.app.*",
        // Slidepad's web pages run in WebKit, which deletes a letter and its
        // combining mark with one Backspace, as in Safari.
        "com.slidepad.slidepad"
    ])

    private static let browserApps = BundlePatternSet([
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview",
        "com.apple.Safari.WebApp.*",
        "org.mozilla.firefox",
        "org.mozilla.firefoxdeveloperedition",
        "org.mozilla.nightly",
        "net.waterfox.waterfox",
        "io.gitlab.librewolf-community",
        "com.floorp.floorp",
        "app.zen-browser.zen",
        "com.google.Chrome",
        "com.google.Chrome.canary",
        "com.google.Chrome.dev",
        "com.google.Chrome.beta",
        "org.chromium.Chromium",
        "com.brave.Browser",
        "com.brave.Browser.beta",
        "com.brave.Browser.nightly",
        "com.microsoft.edgemac",
        "com.microsoft.edgemac.Dev",
        "com.microsoft.edgemac.Beta",
        "com.microsoft.edgemac.Canary",
        "com.microsoft.Edge",
        "com.microsoft.Edge.Dev",
        "com.openai.atlas",
        "com.openai.atlas.beta",
        "com.thebrowser.Browser",
        "company.thebrowser.Browser",
        "company.thebrowser.dia",
        "ai.perplexity.comet",
        "com.visualkit.browser",
        "com.coccoc.browser",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "com.operasoftware.OperaGX",
        "com.kagi.kagimacOS",
        "com.duckduckgo.macos.browser",
        // Slidepad, a slide-over WebKit browser. As a plain app it got the
        // non-browser placeholder fix inside its web pages, and Instagram's
        // message box threw that edit away: "rooif" came out as "Roi".
        "com.slidepad.slidepad",
        "com.sigmaos.sigmaos.macos",
        "com.pushplaylabs.sidekick",
        "com.bookry.wavebox",
        "com.mighty.app",
        "com.collovos.naver.whale",
        "ru.yandex.desktop.yandex-browser",
        "com.qoder.ide",
        "com.google.Chrome.app.*",
        "com.google.Chrome.canary.app.*",
        "com.google.Chrome.dev.app.*",
        "com.google.Chrome.beta.app.*",
        "org.chromium.Chromium.app.*",
        "com.brave.Browser.app.*",
        "com.brave.Browser.beta.app.*",
        "com.brave.Browser.nightly.app.*",
        "com.microsoft.edgemac.app.*",
        "com.microsoft.edgemac.Dev.app.*",
        "com.microsoft.edgemac.Beta.app.*",
        "com.microsoft.edgemac.Canary.app.*",
        "com.microsoft.Edge.app.*",
        "com.microsoft.Edge.Dev.app.*",
        "com.openai.atlas.app.*",
        "com.openai.atlas.beta.app.*",
        "com.thebrowser.Browser.app.*",
        "company.thebrowser.Browser.app.*",
        "company.thebrowser.dia.app.*",
        "com.vivaldi.Vivaldi.app.*",
        "com.operasoftware.Opera.app.*",
        "com.operasoftware.OperaGX.app.*",
        "com.coccoc.browser.app.*",
        "com.kagi.kagimacOS.app.*",
        "com.sigmaos.sigmaos.macos.app.*",
        "com.pushplaylabs.sidekick.app.*",
        "com.bookry.wavebox.app.*",
        "com.collovos.naver.whale.app.*",
        "ru.yandex.desktop.yandex-browser.app.*",
        "net.imput.helium",
        "net.imput.helium.app.*",
        "com.tinyspeck.slackmacgap",
        "com.hnc.Discord",
        "com.electron.discord",
        "com.github.GitHubClient",
        "com.figma.Desktop",
        "com.linear",
        "com.logseq.logseq",
        "md.obsidian"
    ])

    private static let terminalApps = BundlePatternSet([
        "com.apple.Terminal",
        "io.alacritty",
        "com.mitchellh.ghostty",
        "net.kovidgoyal.kitty",
        "com.github.wez.wezterm",
        "com.raphaelamorim.rio",
        "com.googlecode.iterm2",
        "dev.warp.Warp-Stable",
        "co.zeit.hyper",
        "org.tabby",
        "com.termius-dmg.mac",
        "com.cmuxterm.app"
    ])

    private static let fastTerminalApps = BundlePatternSet([
        "io.alacritty",
        "com.mitchellh.ghostty",
        "com.raphaelamorim.rio"
    ])

    private static let mediumTerminalApps = BundlePatternSet([
        "com.apple.Terminal",
        "net.kovidgoyal.kitty",
        "com.github.wez.wezterm",
        "com.googlecode.iterm2",
        "dev.warp.Warp-Stable",
        "co.zeit.hyper",
        "org.tabby",
        "com.termius-dmg.mac",
        "com.cmuxterm.app"
    ])

    private static let chatApps = BundlePatternSet([
        "com.tinyspeck.slackmacgap",
        "ru.keepcoder.Telegram",
        "net.whatsapp.WhatsApp",
        "com.hnc.Discord",
        "com.electron.discord",
        "us.zoom.xos",
        "com.microsoft.teams2",
        "com.microsoft.teams",
        "com.facebook.archon",
        "com.vng.zalo"
    ])

    private static let officeApps = BundlePatternSet([
        "com.microsoft.Outlook",
        "com.microsoft.Word",
        "com.microsoft.Excel",
        "com.microsoft.Powerpoint",
        "com.apple.mail",
        "com.apple.iWork.Pages",
        "com.apple.iWork.Numbers",
        "com.apple.iWork.Keynote"
    ])

    private static let systemUIApps = BundlePatternSet([
        "com.apple.systemuiserver",
        "com.apple.loginwindow",
        "com.apple.SecurityAgent",
        "com.apple.NotificationCenter",
        "com.apple.controlcenter"
    ])

    private static let vscodeFamilyApps: Set<String> = [
        "com.microsoft.vscode",
        "com.microsoft.vscodeinsiders",
        "com.visualstudio.code.oss",
        "com.vscodium",
        "com.vscodium.codium",
        "com.google.antigravity",
        "com.todesktop.cursor",
        "com.todesktop.230313mzl4w4u92",
        "com.qoder.ide",
    ]

    // Qoder combines a VS Code-style editor with a Quest prompt implemented
    // as a Chromium command surface. Quest is identified through the
    // address-bar-shaped accessibility fallback, but uses paced delete and
    // Unicode events plus a short settle delay. Monaco and the integrated
    // terminal keep the regular editor paths.
    private static let hybridBrowserEditorApps = BundlePatternSet([
        "com.qoder.ide",
    ])

    // Fields that drop synthetic keys: PHTV edits their text through
    // Accessibility. ChatGPT's Skydive tells typing people from programs that
    // type, so its prompt only ever took the plain letters (issue #247).
    private static let forcePrecomposedApps = BundlePatternSet([
        "com.apple.Spotlight",
        "com.apple.systemuiserver",
        "com.openai.sky.dive",
        "com.raycast.*"
    ])

    private static let precomposedBatchedApps = BundlePatternSet([
        "net.whatsapp.WhatsApp",
        "notion.id"
    ])

    private static let zaloApps = BundlePatternSet([
        "com.vng.zalo"
    ])

    private static let microsoftTeamsApps = BundlePatternSet([
        "com.microsoft.teams2",
        "com.microsoft.teams"
    ])

    // Media and canvas apps can stall synchronous Accessibility queries
    // during playback or panning. Avoid AX work on their event-tap path,
    // including repeated Space keydowns and mouse-triggered session resets.
    private static let lowLatencyEventContextApps = BundlePatternSet([
        "com.blackmagic-design.DaVinciResolve*",
        "com.adobe.Photoshop*"
    ])

    /// The window of a virtual machine (Winport). The keys go to a program
    /// inside it: Accessibility knows nothing of its text fields, and macOS
    /// applies no Text Replacements there. Winport has what PHTV sends typed in
    /// that program as text, in order with the keys, so a word goes at once.
    private static let virtualMachineApps = BundlePatternSet([
        "com.phamhungtien.Winport",
        "com.phamhungtien.Winport.*"
    ])

    /// Fields here hold passwords, often in plain sight and without saying so
    /// to macOS. No input method belongs in them.
    private static let passwordManagerApps = BundlePatternSet([
        "com.apple.Passwords",
        "com.apple.keychainaccess",
        "com.1password.*",
        "com.agilebits.*",
        "com.bitwarden.desktop",
        "com.dashlane.*",
        "com.lastpass.*",
        "com.nordsec.nordpass*",
        "com.callpod.keepermac.*",
        "com.siber.gsserver*",
        "in.sinew.Enpass-Desktop*",
        "me.proton.pass.*",
        "org.keepassxc.keepassxc",
        "com.markmcguill.strongbox*",
        "com.hicknhacksoftware.MacPass",
        "com.keeweb.*",
        "com.outercorner.Secrets*"
    ])

    /// Windows in which macOS asks for a password, or for a yes or no.
    private static let systemPromptApps = BundlePatternSet([
        "com.apple.SecurityAgent",
        "com.apple.loginwindow",
        "com.apple.LocalAuthentication.UIAgent",
        "com.apple.AuthenticationServicesCore.AuthenticationServicesAgent",
        "com.apple.UserNotificationCenter",
        "com.apple.accessibility.universalAccessAuthWarn",
        "com.apple.ScreenSaver.Engine"
    ])

    /// Apps that must not lose the keyboard, not even for a moment: Finder ends
    /// renaming a file, an exam browser takes it for leaving the exam.
    private static let keyboardSensitiveApps = BundlePatternSet([
        "com.apple.finder",
        "org.safeexambrowser.*",
        "com.respondus.*"
    ])

    /// Chromium shows an installed web page in an app of its own, which has
    /// none of Chromium's files inside.
    private static let chromiumWebApps = BundlePatternSet([
        "com.google.Chrome.app.*",
        "com.google.Chrome.canary.app.*",
        "com.google.Chrome.dev.app.*",
        "com.google.Chrome.beta.app.*",
        "org.chromium.Chromium.app.*",
        "com.brave.Browser.app.*",
        "com.brave.Browser.beta.app.*",
        "com.brave.Browser.nightly.app.*",
        "com.microsoft.edgemac.app.*",
        "com.microsoft.edgemac.Dev.app.*",
        "com.microsoft.edgemac.Beta.app.*",
        "com.microsoft.edgemac.Canary.app.*",
        "com.coccoc.browser.app.*",
        "com.vivaldi.Vivaldi.app.*"
    ])

    private static let stepByStepApps = BundlePatternSet([
        "com.apple.loginwindow",
        "com.apple.SecurityAgent",
        "com.alfredapp.Alfred",
        "com.apple.launchpad",
        "notion.id",
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview",
        "com.apple.Safari.WebApp.*",
        "com.apple.mail"
    ])

    // TeXstudio's QEditor rejects QKeyEvent::text() longer than one UTF-16
    // unit. This is an editor-specific restriction, not a general Qt rule.
    private static let singleUnitUnicodeEventApps = BundlePatternSet([
        "texstudio"
    ])

    // Outlook can rewrite the committed word on Space unless we break the editor's
    // replacement/autocorrect cycle before replaying the composed text.
    private static let legacySpaceCommitFixApps = BundlePatternSet([
        "com.microsoft.Outlook"
    ])

    // Coc Coc's Chromium UI can expose suggestion/search inputs as plain text fields.
    // Use stricter address-bar detection there to avoid applying omnibox fixes to
    // unrelated browser search/history fields.
    //
    // Note: Dia (`company.thebrowser.dia`) was removed from this list — its Cmd+T
    // command bar exposes role `AXTextArea` with `AXIdentifier=commandBarTextField`
    // outside any `AXWebArea`, with no positive keyword match in title/description.
    // Strict mode forced the `default` branch in `addressBarClassification` to
    // return `false`, so the SendEmptyCharacter+1 omnibox fix never ran on the
    // first focus → first character was duplicated (e.g., `trần` → `traần`).
    // Removing Dia here restores the standard non-strict path used by Chrome,
    // Edge, etc. Dia does not appear to surface Coc Coc-style suggestion text
    // fields, so this is safe.
    private static let strictAddressBarDetectionApps = BundlePatternSet([
        "com.coccoc.browser",
        "com.coccoc.browser.app.*",
        "com.microsoft.edgemac",
        "com.microsoft.edgemac.Dev",
        "com.microsoft.edgemac.Beta",
        "com.microsoft.edgemac.Canary",
        "com.microsoft.edgemac.app.*",
        "com.microsoft.edgemac.Dev.app.*",
        "com.microsoft.edgemac.Beta.app.*",
        "com.microsoft.edgemac.Canary.app.*",
        "com.microsoft.Edge",
        "com.microsoft.Edge.Dev",
        "com.microsoft.Edge.app.*",
        "com.microsoft.Edge.Dev.app.*"
    ])

    /// Apps that show their window as a panel over the app in front
    /// (Slidepad, Skydive). While one of them owns the focused element, it is
    /// where the keys go, even if the key event or the front app names the
    /// app underneath.
    private static let overlayPanelApps = BundlePatternSet([
        "com.openai.sky.dive",
        "com.slidepad.slidepad"
    ])

    /// Browsers whose own address field has no inline completion, so the
    /// address-bar placeholder fix is never needed there. In Slidepad a wrong
    /// Accessibility answer (focus reported outside the web page) would put
    /// the placeholder into the page, and Instagram's message box throws the
    /// whole correction away.
    private static let browsersWithoutInlineAddressCompletion = BundlePatternSet([
        "com.slidepad.slidepad"
    ])

    private static let vivaldiApps = BundlePatternSet([
        "com.vivaldi.Vivaldi",
        "com.vivaldi.Vivaldi.app.*"
    ])

    // Word is not among them: its document completes nothing, and with a letter
    // more at the end of a line the whole paragraph moved with every accent.
    private static let appsThatCompleteInTexts = BundlePatternSet([
        "com.microsoft.Excel",
        "com.microsoft.Powerpoint",
        "com.microsoft.Outlook",
        "com.microsoft.onenote.mac",
        "com.apple.iWork.Numbers",
        "org.libreoffice.*",
        "org.openoffice.*",
        "com.kingsoft.wpsoffice.*",
        "asc.onlyoffice.*"
    ])

    private static let chromiumApps = BundlePatternSet([
        "com.vng.zalo",
        "com.facebook.archon*",
        "com.anthropic.claudefordesktop",
        "com.microsoft.teams",
        "com.microsoft.teams2",
        "com.skype.skype",
        "com.spotify.client",
        "com.postmanlabs.mac",
        "org.whispersystems.signal-desktop"
    ])

    /// Apps whose web editors can apply a synthetic Backspace after the
    /// replacement text that was sent right behind it. In Slidepad the
    /// Instagram message box showed the new letter and then lost it to the
    /// late Backspace, so "rooif" stayed "roi". There PHTV waits after each
    /// Backspace, as key repeat does, before the next key goes out.
    private static let pacedReplacementApps = BundlePatternSet([
        "com.slidepad.slidepad"
    ])

    static let defaultPacedReplacementDelayMs = 40
    static let maxPacedReplacementDelayMs = 250
    /// Hidden setting for tuning the wait on a slow machine:
    /// `defaults write com.phamhungtien.phtv PacedReplacementDelayMs -int 80`
    static let pacedReplacementDelayDefaultsKey = "PacedReplacementDelayMs"

    private static let appListMatchingAliases: [String: String] = [
        "com.apple.spotlight": "com.apple.spotlight",
        "com.apple.systemuiserver": "com.apple.spotlight",
        "com.apple.apps.launcher": "com.apple.spotlight",
        "com.apple.launchpad": "com.apple.launchpad",
        "com.apple.launchpad.launcher": "com.apple.launchpad"
    ]

    private static func normalizedSearchTokens(from value: String?) -> [String] {
        guard let normalized = value?
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .lowercased(),
            !normalized.isEmpty else {
            return []
        }

        return normalized
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    private static func normalizeBundleId(_ bundleId: String?) -> String? {
        PHTVBundleIdMatching.canonical(bundleId)
    }

    static func canonicalBundleIdForAppListMatching(_ bundleId: String?) -> String? {
        guard let normalized = normalizeBundleId(bundleId) else {
            return nil
        }
        return appListMatchingAliases[normalized] ?? normalized
    }

    static func bundleId(_ bundleId: String?, matchesAppListBundleId appListBundleId: String?) -> Bool {
        guard let lhs = canonicalBundleIdForAppListMatching(bundleId),
              let rhs = canonicalBundleIdForAppListMatching(appListBundleId) else {
            return false
        }
        return lhs == rhs
    }

    static func isBrowserApp(_ bundleId: String?) -> Bool {
        browserApps.contains(bundleId)
    }

    /// Desktop apps that get browser input handling but are not web browsers;
    /// they do not apply macOS Text Replacements themselves.
    private static let desktopAppsHandledAsBrowsers = BundlePatternSet([
        "com.qoder.ide",
        "com.tinyspeck.slackmacgap",
        "com.hnc.Discord",
        "com.electron.discord",
        "com.github.GitHubClient",
        "com.figma.Desktop",
        "com.linear",
        "com.logseq.logseq",
        "md.obsidian"
    ])

    /// Any page of the web can be open here.
    static func showsWebPages(_ bundleId: String?) -> Bool {
        isBrowserApp(bundleId) && !desktopAppsHandledAsBrowsers.contains(bundleId)
    }

    /// Gecko browsers do not apply macOS Text Replacements in web pages.
    private static let geckoBrowserApps = BundlePatternSet([
        "org.mozilla.firefox",
        "org.mozilla.firefoxdeveloperedition",
        "org.mozilla.nightly",
        "net.waterfox.waterfox",
        "io.gitlab.librewolf-community",
        "com.floorp.floorp",
        "app.zen-browser.zen"
    ])

    /// Browsers with Chromium's own address bar, which does not apply macOS
    /// Text Replacements even though their web pages do.
    private static let chromiumAddressBarApps = BundlePatternSet([
        "com.google.Chrome",
        "com.google.Chrome.canary",
        "com.google.Chrome.dev",
        "com.google.Chrome.beta",
        "org.chromium.Chromium",
        "com.brave.Browser",
        "com.brave.Browser.beta",
        "com.brave.Browser.nightly",
        "com.microsoft.edgemac",
        "com.microsoft.edgemac.Dev",
        "com.microsoft.edgemac.Beta",
        "com.microsoft.edgemac.Canary",
        "com.microsoft.Edge",
        "com.microsoft.Edge.Dev",
        "com.coccoc.browser",
        "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera",
        "com.operasoftware.OperaGX",
        "com.collovos.naver.whale",
        "ru.yandex.desktop.yandex-browser",
        "net.imput.helium"
    ])

    /// Chromium and WebKit browsers apply macOS Text Replacements in web text
    /// fields themselves (Safari also in its address bar). If PHTV expands the
    /// imported shortcut too, the two edits overlap and part of the expansion
    /// is duplicated (issue #245).
    static func appliesNativeTextReplacementInWebPages(_ bundleId: String?) -> Bool {
        showsWebPages(bundleId) && !geckoBrowserApps.contains(bundleId)
    }

    /// Chromium's address bar does not apply macOS Text Replacements, so PHTV
    /// expands them there.
    static func addressBarSkipsNativeTextReplacement(_ bundleId: String?) -> Bool {
        chromiumAddressBarApps.contains(bundleId)
    }

    static func isSpotlightLikeApp(_ bundleId: String?) -> Bool {
        forcePrecomposedApps.contains(bundleId)
    }

    static func isVirtualMachineApp(_ bundleId: String?) -> Bool {
        virtualMachineApps.contains(bundleId)
    }

    static func isPasswordManagerApp(_ bundleId: String?) -> Bool {
        passwordManagerApps.contains(bundleId)
    }

    static func isSystemPromptApp(_ bundleId: String?) -> Bool {
        systemPromptApps.contains(bundleId)
    }

    static func isKeyboardSensitiveApp(_ bundleId: String?) -> Bool {
        keyboardSensitiveApps.contains(bundleId)
    }

    static func isChromiumWebApp(_ bundleId: String?) -> Bool {
        chromiumWebApps.contains(bundleId)
    }

    static func needsPrecomposedBatched(_ bundleId: String?) -> Bool {
        precomposedBatchedApps.contains(bundleId) || isVirtualMachineApp(bundleId)
    }

    static func needsStepByStep(_ bundleId: String?) -> Bool {
        stepByStepApps.contains(bundleId)
    }

    static func needsSingleUnitUnicodeEvents(_ bundleId: String?) -> Bool {
        singleUnitUnicodeEventApps.contains(bundleId)
    }

    static func isChatApp(_ bundleId: String?) -> Bool {
        chatApps.contains(bundleId)
    }

    static func isOfficeApp(_ bundleId: String?) -> Bool {
        officeApps.contains(bundleId)
    }

    static func isSystemUIApp(_ bundleId: String?) -> Bool {
        systemUIApps.contains(bundleId)
    }

    static func isZaloApp(_ bundleId: String?) -> Bool {
        zaloApps.contains(bundleId)
    }

    static func isMicrosoftTeamsApp(_ bundleId: String?) -> Bool {
        microsoftTeamsApps.contains(bundleId)
    }

    static func prefersLowLatencyEventContext(_ bundleId: String?) -> Bool {
        lowLatencyEventContextApps.contains(bundleId) || isVirtualMachineApp(bundleId)
    }

    static func isZaloContext(
        bundleId: String?,
        document: String?,
        windowTitle: String?
    ) -> Bool {
        if isZaloApp(bundleId) {
            return true
        }

        guard isBrowserApp(bundleId) else {
            return false
        }

        if let document,
           let host = URL(string: document)?.host?.lowercased(),
           host == "zalo.me" || host.hasSuffix(".zalo.me") {
            return true
        }

        return normalizedSearchTokens(from: windowTitle).contains("zalo")
    }

    static func isGoogleSheetsContext(
        bundleId: String?,
        document: String?,
        windowTitle: String?
    ) -> Bool {
        guard isBrowserApp(bundleId) else {
            return false
        }

        if let document = document?.lowercased(),
           document.contains("docs.google.com/spreadsheets") {
            return true
        }

        if let windowTitle = windowTitle?.lowercased(),
           windowTitle.contains("google sheets") ||
           windowTitle.contains("google trang tính") {
            return true
        }

        return false
    }

    static func needsLegacySpaceCommitFix(_ bundleId: String?) -> Bool {
        legacySpaceCommitFixApps.contains(bundleId)
    }

    static func needsStrictAddressBarDetection(_ bundleId: String?) -> Bool {
        strictAddressBarDetectionApps.contains(bundleId)
    }

    static func supportsNativeSystemTextReplacements(_ bundleId: String?) -> Bool {
        supportsNativeSystemTextReplacements(
            bundleId,
            document: nil,
            windowTitle: nil
        )
    }

    /// Whether macOS Text Replacements are applied by the app itself, so PHTV
    /// leaves the imported shortcuts to it. When both expand a shortcut, the
    /// two asynchronous edits overlap and duplicate part of the expansion
    /// (issues #219, #245). In Gecko browsers only some AI web editors apply
    /// them, in script.
    static func supportsNativeSystemTextReplacements(
        _ bundleId: String?,
        document: String?,
        windowTitle: String?
    ) -> Bool {
        guard let normalized = normalizeBundleId(bundleId) else {
            return false
        }

        if isBrowserApp(normalized) {
            // Zalo's web editor gets PHTV's expansion, like its desktop app.
            if isZaloContext(bundleId: normalized, document: document, windowTitle: windowTitle) {
                return false
            }
            return appliesNativeTextReplacementInWebPages(normalized) ||
                supportsNativeTextReplacementInKnownWebContext(
                    document: document,
                    windowTitle: windowTitle
                )
        }

        if isZaloApp(normalized) ||
           isMicrosoftTeamsApp(normalized) ||
           isTerminalApp(normalized) ||
           isIDEApp(normalized) ||
           isSpotlightLikeApp(normalized) ||
           isVirtualMachineApp(normalized) {
            return false
        }

        return true
    }

    private static let nativeTextReplacementWebHosts: Set<String> = [
        "kimi.com",
        "kimi.ai",
        "grok.com",
        "gemini.google.com",
        "chatgpt.com",
        "claude.ai",
        "perplexity.ai"
    ]

    private static let nativeTextReplacementWebTitleTokens: Set<String> = [
        "kimi",
        "grok",
        "gemini",
        "chatgpt",
        "claude",
        "perplexity"
    ]

    private static func supportsNativeTextReplacementInKnownWebContext(
        document: String?,
        windowTitle: String?
    ) -> Bool {
        if let document,
           let host = URL(string: document)?.host?.lowercased() {
            if nativeTextReplacementWebHosts.contains(host) ||
               nativeTextReplacementWebHosts.contains(where: {
                   host.hasSuffix(".\($0)")
               }) {
                return true
            }
        }

        guard let windowTitle else {
            return false
        }
        let tokens = windowTitle
            .lowercased()
            .split { !$0.isLetter && !$0.isNumber }
        return tokens.contains { nativeTextReplacementWebTitleTokens.contains(String($0)) }
    }

    static func containsUnicodeCompound(_ bundleId: String?) -> Bool {
        unicodeCompoundApps.contains(bundleId)
    }

    static func isSafariApp(_ bundleId: String?) -> Bool {
        safariApps.contains(bundleId)
    }

    static func isNotionApp(_ bundleId: String?) -> Bool {
        normalizeBundleId(bundleId) == "notion.id"
    }

    static func isOverlayPanelApp(_ bundleId: String?) -> Bool {
        overlayPanelApps.contains(bundleId)
    }

    /// Whether this app has an address bar that completes what is typed in it.
    /// Discord and the like are handled as browsers but have none.
    static func completesAddresses(_ bundleId: String?) -> Bool {
        showsWebPages(bundleId) && !browsersWithoutInlineAddressCompletion.contains(bundleId)
    }

    /// Browsers whose own window is a page to Accessibility, address bar and
    /// all.
    static func drawsItselfAsPage(_ bundleId: String?) -> Bool {
        geckoBrowserApps.contains(bundleId) || vivaldiApps.contains(bundleId)
    }

    /// Spreadsheets complete what is typed in a cell, which is a text of
    /// several lines to Accessibility. So may the other programs of an office.
    static func completesInTexts(_ bundleId: String?) -> Bool {
        appsThatCompleteInTexts.contains(bundleId)
    }

    /// Built like a browser, though nobody would call it one. Others are known
    /// by what is inside them, see `PHTVChromiumApps`.
    static func isChromiumApp(_ bundleId: String?) -> Bool {
        chromiumApps.contains(bundleId) || vscodeFamilyApps.contains(normalizeBundleId(bundleId) ?? "")
    }

    /// Wait after each synthetic Backspace for this app, in milliseconds;
    /// 0 when the app needs none.
    static func pacedReplacementDelayMs(_ bundleId: String?) -> Int {
        pacedReplacementDelayMs(bundleId, defaults: .standard)
    }

    static func pacedReplacementDelayMs(_ bundleId: String?, defaults: UserDefaults) -> Int {
        guard pacedReplacementApps.contains(bundleId) else { return 0 }
        guard defaults.object(forKey: pacedReplacementDelayDefaultsKey) != nil else {
            return defaultPacedReplacementDelayMs
        }
        let configured = defaults.integer(forKey: pacedReplacementDelayDefaultsKey)
        return min(max(configured, 0), maxPacedReplacementDelayMs)
    }

    static func needsNiceSpace(_ bundleId: String?) -> Bool {
        niceSpaceApps.contains(bundleId)
    }

    static func isTerminalApp(_ bundleId: String?) -> Bool {
        terminalApps.contains(bundleId)
    }

    static func isFastTerminalApp(_ bundleId: String?) -> Bool {
        fastTerminalApps.contains(bundleId)
    }

    static func isMediumTerminalApp(_ bundleId: String?) -> Bool {
        mediumTerminalApps.contains(bundleId)
    }

    static func isVSCodeFamilyApp(_ bundleId: String?) -> Bool {
        guard let normalized = normalizeBundleId(bundleId) else {
            return false
        }
        return vscodeFamilyApps.contains(normalized)
    }

    static func usesHybridBrowserEditorFix(_ bundleId: String?) -> Bool {
        hybridBrowserEditorApps.contains(bundleId)
    }

    static func isJetBrainsApp(_ bundleId: String?) -> Bool {
        guard let normalized = normalizeBundleId(bundleId) else {
            return false
        }
        return normalized.hasPrefix("com.jetbrains.") || normalized == "com.google.android.studio"
    }

    static func isIDEApp(_ bundleId: String?) -> Bool {
        isVSCodeFamilyApp(bundleId) || isJetBrainsApp(bundleId)
    }

    /// Whether a name says that something is a terminal: "Terminal 1, zsh",
    /// "Terminal tool window", "xterm-helper". The name of a file that is being
    /// edited, "terminal.ts", does not.
    static func namesTerminal(_ value: String?) -> Bool {
        guard let value = value?.lowercased() else { return false }
        return ["terminal", "xterm"].contains { word in
            var rest = value[...]
            while let range = rest.range(of: word) {
                let isPartOfWord = range.lowerBound > value.startIndex && value[value.index(before: range.lowerBound)].isLetter
                rest = value[range.upperBound...]
                let isFile = rest.first == "." && rest.dropFirst().first?.isLetter == true && !rest.hasPrefix(".integrated")
                if !isPartOfWord, !isFile { return true }
            }
            return false
        }
    }

    static func containsClaudeCodeKeyword(_ value: String?) -> Bool {
        let tokens = normalizedSearchTokens(from: value)
        guard !tokens.isEmpty else {
            return false
        }

        if tokens.contains("claude") || tokens.contains("claudecode") {
            return true
        }
        return false
    }
}
