//
//  EngineMacroSnippetRuntime.swift
//  PHTV
//  Created by Phạm Hùng Tiến on 2026.
//  Copyright © 2026 Phạm Hùng Tiến. All rights reserved.
//

import Foundation

private let engineSnippetTokenCharacters: Set<Character> = ["d", "M", "y", "H", "m", "s"]
/// What stands next to them without making a word: "HHhmm", "HHhmmpssg".
private let engineSnippetUnitCharacters: Set<Character> = ["h", "p", "g"]
private final class EngineSnippetCounterStateBox: @unchecked Sendable {
    let lock = NSLock()
    var values: [String: Int] = [:]
}
private let engineSnippetCounterState = EngineSnippetCounterStateBox()

enum EngineMacroSnippetType {
    static let staticContent: Int32 = 0
    static let date: Int32 = 1
    static let time: Int32 = 2
    static let dateTime: Int32 = 3
    static let clipboard: Int32 = 4
    static let random: Int32 = 5
    static let counter: Int32 = 6
    static let systemTextReplacement: Int32 = 7
}

enum EngineMacroSnippetRuntime {
    private static func twoDigitString(_ value: Int) -> String {
        String(format: "%02d", value)
    }

    /// "Hà Nội, ngày dd tháng MM năm yyyy": a letter on its own in a word is
    /// part of that word, the H of "Hà" is no hour. Scripts without capitals
    /// make no such words: "yyyy年M月d日".
    static func formatted(_ format: String, date: Date) -> String {
        let components = Calendar.current.dateComponents([.day, .month, .year, .hour, .minute, .second], from: date)
        let day = components.day ?? 0
        let month = components.month ?? 0
        let year = components.year ?? 0
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        let second = components.second ?? 0

        var output = ""
        var lastCharacter: Character?
        var repeatCount = 0
        var isInWord = false

        func flushRepeat() {
            guard let character = lastCharacter, repeatCount > 0 else {
                return
            }
            defer { repeatCount = 0 }
            if isInWord, repeatCount == 1 {
                output.append(character)
                return
            }

            switch character {
            case "d":
                output.append(repeatCount >= 2 ? twoDigitString(day) : String(day))
            case "M":
                output.append(repeatCount >= 2 ? twoDigitString(month) : String(month))
            case "y":
                if repeatCount >= 4 {
                    output.append(String(year))
                } else {
                    output.append(twoDigitString(year % 100))
                }
            case "H":
                output.append(repeatCount >= 2 ? twoDigitString(hour) : String(hour))
            case "m":
                output.append(repeatCount >= 2 ? twoDigitString(minute) : String(minute))
            case "s":
                output.append(repeatCount >= 2 ? twoDigitString(second) : String(second))
            default:
                for _ in 0..<repeatCount {
                    output.append(character)
                }
            }
        }

        for (index, character) in zip(format.indices, format) {
            if !character.isCased || !(lastCharacter?.isCased ?? false) {
                flushRepeat()
                isInWord = format[index...].prefix(while: \.isCased).contains {
                    !engineSnippetTokenCharacters.contains($0) && !engineSnippetUnitCharacters.contains($0)
                }
            }
            if character == lastCharacter, engineSnippetTokenCharacters.contains(character) {
                repeatCount += 1
            } else {
                flushRepeat()
                lastCharacter = character
                repeatCount = 1
            }
        }
        flushRepeat()

        return output
    }

    private static func randomValue(from list: String) -> String {
        guard !list.isEmpty else {
            return ""
        }

        let items = list
            .split(separator: ",", omittingEmptySubsequences: false)
            .compactMap { part -> String? in
                let trimmed = String(part).trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
                return trimmed.isEmpty ? nil : trimmed
            }

        guard !items.isEmpty else {
            return list
        }
        return items[Int.random(in: 0..<items.count)]
    }

    private static func counterValue(prefix: String) -> String {
        engineSnippetCounterState.lock.lock()
        defer {
            engineSnippetCounterState.lock.unlock()
        }

        let nextValue = (engineSnippetCounterState.values[prefix] ?? 0) + 1
        engineSnippetCounterState.values[prefix] = nextValue
        return "\(prefix)\(nextValue)"
    }

    static func content(snippetType: Int32, format: String) -> String {
        switch snippetType {
        case EngineMacroSnippetType.date:
            return formatted(format.isEmpty ? "dd/MM/yyyy" : format, date: Date())
        case EngineMacroSnippetType.time:
            return formatted(format.isEmpty ? "HH:mm:ss" : format, date: Date())
        case EngineMacroSnippetType.dateTime:
            return formatted(format.isEmpty ? "dd/MM/yyyy HH:mm" : format, date: Date())
        case EngineMacroSnippetType.clipboard:
            // Clipboard snippets are handled in AppDelegate layer.
            return ""
        case EngineMacroSnippetType.random:
            return randomValue(from: format)
        case EngineMacroSnippetType.counter:
            return counterValue(prefix: format)
        case EngineMacroSnippetType.staticContent:
            return format
        default:
            return format
        }
    }
}
