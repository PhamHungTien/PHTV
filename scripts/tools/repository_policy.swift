#!/usr/bin/env swift

import Foundation

struct PolicyFailure: Error, CustomStringConvertible {
    let description: String
}

let scriptURL = URL(fileURLWithPath: #filePath)
let root = scriptURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let fileManager = FileManager.default
var failures: [String] = []

func fail(_ message: String) { failures.append(message) }
func contents(_ url: URL) -> String { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }
func files(under url: URL, extension wanted: String? = nil) -> [URL] {
    guard let enumerator = fileManager.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey]) else { return [] }
    return enumerator.compactMap { item in
        guard let url = item as? URL, (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { return nil }
        return wanted == nil || url.pathExtension == wanted ? url : nil
    }
}

// GitHub Actions must be immutable references.
for workflow in files(under: root.appendingPathComponent(".github/workflows"), extension: "yml") {
    for (lineNumber, line) in contents(workflow).components(separatedBy: .newlines).enumerated() {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("uses:") else { continue }
        let reference = trimmed.dropFirst("uses:".count).split(separator: "#", maxSplits: 1)[0].trimmingCharacters(in: .whitespaces)
        if reference.hasPrefix("./") { continue }
        let parts = reference.split(separator: "@", maxSplits: 1)
        let revision = parts.count == 2 ? String(parts[1]) : ""
        if revision.range(of: #"^[0-9a-f]{40}$"#, options: .regularExpression) == nil {
            fail("\(workflow.path.replacingOccurrences(of: root.path + "/", with: "")):\(lineNumber + 1) must pin a full action SHA")
        }
    }
}

// Sparkle must be pinned to one exact version, and the lockfile checked in with it.
let sparkleRequirement = #"https://github\.com/sparkle-project/Sparkle";\s*requirement = \{\s*kind = exactVersion;\s*version = ([0-9.]+);"#
let resolvedURL = root.appendingPathComponent("Apps/macOS/PHTV.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved")
do {
    let project = contents(root.appendingPathComponent("Apps/macOS/PHTV.xcodeproj/project.pbxproj"))
    guard let requirement = try NSRegularExpression(pattern: sparkleRequirement)
            .firstMatch(in: project, range: NSRange(project.startIndex..., in: project)),
          let range = Range(requirement.range(at: 1), in: project) else {
        throw PolicyFailure(description: "the project does not ask for one exact version of Sparkle")
    }
    let pinned = String(project[range])
    let data = try Data(contentsOf: resolvedURL)
    let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
    let pins = object?["pins"] as? [[String: Any]] ?? []
    guard let sparkle = pins.first(where: { $0["identity"] as? String == "sparkle" }),
          let state = sparkle["state"] as? [String: Any],
          state["version"] as? String == pinned,
          let revision = state["revision"] as? String,
          revision.range(of: #"^[0-9a-f]{40}$"#, options: .regularExpression) != nil else {
        throw PolicyFailure(description: "Sparkle is not locked to \(pinned) with a full revision")
    }
} catch { fail("Package.resolved: \(error)") }

// Privacy declarations for the online Picker boundary.
do {
    let data = try Data(contentsOf: root.appendingPathComponent("Apps/macOS/PHTV/PrivacyInfo.xcprivacy"))
    let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
    let entries = plist?["NSPrivacyCollectedDataTypes"] as? [[String: Any]] ?? []
    let declared = Set(entries.compactMap { $0["NSPrivacyCollectedDataType"] as? String })
    let expected: Set<String> = [
        "NSPrivacyCollectedDataTypeUserID", "NSPrivacyCollectedDataTypeSearchHistory",
        "NSPrivacyCollectedDataTypeProductInteraction", "NSPrivacyCollectedDataTypeAdvertisingData",
        "NSPrivacyCollectedDataTypeCoarseLocation",
    ]
    if !expected.isSubset(of: declared) { fail("PrivacyInfo.xcprivacy is missing Picker data declarations") }
} catch { fail("PrivacyInfo.xcprivacy: \(error)") }

let swiftFiles = files(under: root.appendingPathComponent("Apps/macOS/PHTV"), extension: "swift")
let allSwift = swiftFiles.map(contents).joined(separator: "\n")
let nslogCount = allSwift.components(separatedBy: "NSLog(").count - 1
let uncheckedCount = allSwift.components(separatedBy: "@unchecked Sendable").count - 1
if nslogCount > 344 { fail("Legacy NSLog budget grew to \(nslogCount) (maximum 344)") }
if uncheckedCount > 35 { fail("@unchecked Sendable budget grew to \(uncheckedCount) (maximum 35)") }
if allSwift.contains("nonisolated(unsafe)") { fail("nonisolated(unsafe) global state is prohibited") }
for line in allSwift.components(separatedBy: .newlines) where line.contains("PHTVLogger") || line.contains("NSLog") {
    for value in [".shortcut", ".expansion", "trimmedCode", "trimmedName", "releaseNotes.prefix", "searchText"]
    where line.contains(value) {
        fail("A log statement includes user content via \(value)")
    }
}

let sensitivePickerFiles = [
    "Apps/macOS/PHTV/Data/KlipyAPIClient.swift", "Apps/macOS/PHTV/Services/MediaStorageHelper.swift",
    "Apps/macOS/PHTV/UI/Picker/ContentViews/GIFOnlyView.swift",
    "Apps/macOS/PHTV/UI/Picker/ContentViews/StickerOnlyView.swift",
    "Apps/macOS/PHTV/UI/Picker/ContentViews/UnifiedContentView.swift",
]
for relativePath in sensitivePickerFiles {
    let logged = contents(root.appendingPathComponent(relativePath)).components(separatedBy: .newlines)
        .filter { $0.contains("NSLog") || $0.contains("PHTVLogger") }.joined(separator: "\n")
    for value in ["fullURL", ".slug", ".lastPathComponent", ".absoluteString", "ad.targetURL"] where logged.contains(value) {
        fail("\(relativePath) logs sensitive value \(value)")
    }
}

// Local Markdown links must resolve.
var markdown = files(under: root, extension: "md")
markdown.removeAll { $0.path.contains("/.build/") || $0.path.contains("/.git/") }
let linkRegex = try NSRegularExpression(pattern: #"(?<!!)\[[^]]*\]\(([^)]+)\)"#)
for document in markdown {
    let text = contents(document)
    for match in linkRegex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
        guard let range = Range(match.range(at: 1), in: text) else { continue }
        var target = String(text[range]).trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "<>"))
        if target.hasPrefix("#") { continue }
        target = target.split(separator: "#", maxSplits: 1).first.map(String.init) ?? ""
        if target.isEmpty || target.hasPrefix("http://") || target.hasPrefix("https://") || target.hasPrefix("mailto:") { continue }
        let resolved = URL(fileURLWithPath: target, relativeTo: document.deletingLastPathComponent()).standardizedFileURL
        if !fileManager.fileExists(atPath: resolved.path) {
            fail("Broken Markdown link: \(document.lastPathComponent) -> \(target)")
        }
    }
}

// Local tooling is Swift-only; GitHub Actions may still use YAML run blocks.
let prohibited = files(under: root).filter {
    ($0.pathExtension == "py" || $0.pathExtension == "sh")
        && !$0.path.contains("/.build/") && !$0.path.contains("/.git/")
}
if !prohibited.isEmpty { fail("Non-Swift local tools remain: \(prohibited.map(\.lastPathComponent).joined(separator: ", "))") }

// Shipping app and test implementation must stay Swift-only. Resources such
// as binary dictionaries, asset catalogs and plists are intentionally exempt.
let nativeSourceExtensions: Set<String> = ["c", "cc", "cpp", "cxx", "h", "hpp", "m", "mm"]
let nonSwiftAppSources = ["Apps/macOS/PHTV", "Apps/macOS/Tests"]
    .flatMap { files(under: root.appendingPathComponent($0)) }
    .filter { nativeSourceExtensions.contains($0.pathExtension.lowercased()) }
if !nonSwiftAppSources.isEmpty {
    fail("Non-Swift app sources remain: \(nonSwiftAppSources.map(\.lastPathComponent).sorted().joined(separator: ", "))")
}

let executableAllowlist: Set<String> = [
    "scripts/build_and_run.swift",
    "scripts/dev.swift",
    "scripts/tools/generate_dict_binary.swift",
    "scripts/tools/release_notes.swift",
    "scripts/tools/repository_policy.swift",
]
let unexpectedExecutables = files(under: root).filter { url in
    let relativePath = url.path.replacingOccurrences(of: root.path + "/", with: "")
    return !relativePath.hasPrefix(".git/")
        && !relativePath.hasPrefix(".build/")
        && !executableAllowlist.contains(relativePath)
        && fileManager.isExecutableFile(atPath: url.path)
}
if !unexpectedExecutables.isEmpty {
    fail("Unexpected executable files: \(unexpectedExecutables.map(\.lastPathComponent).sorted().joined(separator: ", "))")
}

if !contents(root.appendingPathComponent(".gitignore")).components(separatedBy: .newlines).contains(".codex/") {
    fail(".codex/ must stay ignored")
}

// The repository is intentionally scoped to the shipping macOS product. Keep
// its project and core documentation present after restructures.
let requiredRepositoryArtifacts = [
    "Apps/README.md",
    "Apps/macOS/PHTV.xcodeproj/project.pbxproj",
    "Apps/macOS/PHTV/Info.plist",
    "Apps/macOS/PHTV/PrivacyInfo.xcprivacy",
    "docs/ARCHITECTURE.md",
    "docs/PRIVACY.md",
    "docs/TESTING.md",
    "docs/RELEASING.md",
]
for relativePath in requiredRepositoryArtifacts
where !fileManager.fileExists(atPath: root.appendingPathComponent(relativePath).path) {
    fail("Missing required repository artifact: \(relativePath)")
}

// Every interface string written as L("…") needs English in the String
// Catalog, with the same values. Xcode adds new strings to the catalog when
// it builds; this catches the ones that still lack a translation.
let catalogURL = root.appendingPathComponent("Apps/macOS/PHTV/Resources/Localization/Localizable.xcstrings")
let specifierPattern = #"%(?:\d+\$)?(?:lld|llu|ld|lu|d|u|@|lf|f)"#
let specifierRegex = try! NSRegularExpression(pattern: specifierPattern)
func specifiers(_ text: String) -> [String] {
    specifierRegex.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
        Range($0.range, in: text).map {
            String(text[$0]).replacingOccurrences(of: #"\d+\$"#, with: "", options: .regularExpression)
        }
    }.sorted()
}
if let data = try? Data(contentsOf: catalogURL),
   let catalog = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
   let entries = catalog["strings"] as? [String: [String: Any]] {
    if catalog["sourceLanguage"] as? String != "vi" {
        fail("Localizable.xcstrings must keep Vietnamese as its source language")
    }
    var translated = Set<String>()
    for (key, entry) in entries {
        if entry["shouldTranslate"] as? Bool == false { continue }
        guard let english = (entry["localizations"] as? [String: Any])?["en"] as? [String: Any] else { continue }
        var values: [String] = []
        if let unit = english["stringUnit"] as? [String: Any], unit["state"] as? String == "translated",
           let value = unit["value"] as? String {
            values.append(value)
        }
        if let plural = (english["variations"] as? [String: Any])?["plural"] as? [String: Any] {
            for case let form as [String: Any] in plural.values {
                if let value = (form["stringUnit"] as? [String: Any])?["value"] as? String { values.append(value) }
            }
        }
        guard !values.isEmpty else { continue }
        translated.insert(key)
        for value in values where !value.contains("%#@") && specifiers(value) != specifiers(key) {
            fail("Localizable.xcstrings: English for \"\(key)\" has different values: \"\(value)\"")
        }
    }

    // Turns a source literal into a pattern for its catalog key: each \(…)
    // becomes the format specifier Xcode writes for it.
    func keyPattern(_ literal: String) -> NSRegularExpression? {
        var pattern = "^"
        var index = literal.startIndex
        while index < literal.endIndex {
            let character = literal[index]
            if character == "\\" {
                let next = literal.index(after: index)
                guard next < literal.endIndex else { break }
                if literal[next] == "(" {
                    var depth = 1
                    var cursor = literal.index(after: next)
                    while cursor < literal.endIndex, depth > 0 {
                        if literal[cursor] == "(" { depth += 1 }
                        if literal[cursor] == ")" { depth -= 1 }
                        cursor = literal.index(after: cursor)
                    }
                    pattern += specifierPattern
                    index = cursor
                    continue
                }
                switch literal[next] {
                case "n": pattern += "\n"
                case "t": pattern += "\t"
                default: pattern += NSRegularExpression.escapedPattern(for: String(literal[next]))
                }
                index = literal.index(after: next)
                continue
            }
            pattern += character == "%" ? "%%?" : NSRegularExpression.escapedPattern(for: String(character))
            index = literal.index(after: index)
        }
        return try? NSRegularExpression(pattern: pattern + "$")
    }

    let literalRegex = try! NSRegularExpression(pattern: #"(?<![A-Za-z0-9_.])L\("((?:[^"\\\n]|\\.)*)"\)"#)
    var literalCount = 0
    for file in swiftFiles {
        for line in contents(file).components(separatedBy: .newlines)
        where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
            for match in literalRegex.matches(in: line, range: NSRange(line.startIndex..., in: line)) {
                guard let range = Range(match.range(at: 1), in: line) else { continue }
                literalCount += 1
                let literal = String(line[range])
                guard let pattern = keyPattern(literal),
                      translated.contains(where: { pattern.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil })
                else {
                    fail("\(file.lastPathComponent): no English in Localizable.xcstrings for L(\"\(literal)\")")
                    continue
                }
            }
        }
    }
    if literalCount < 800 { fail("Localization check found only \(literalCount) L(\"…\") strings") }
} else {
    fail("Apps/macOS/PHTV/Resources/Localization/Localizable.xcstrings is missing or unreadable")
}

if failures.isEmpty {
    print("Repository policy checks passed")
} else {
    failures.forEach { fputs("policy: \($0)\n", stderr) }
    exit(1)
}
