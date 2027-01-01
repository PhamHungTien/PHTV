//
//  PHTVCharacterOutputService.swift
//  PHTV
//
//  Does on screen what the engine did to the word.
//
//  Made from OpenKey, © 2019 Mai Vũ Tuyên, GNU GPL v3
//  (https://github.com/tuyenvm/OpenKey); rewritten in Swift and changed since.
//  © 2026 Phạm Hùng Tiến, GNU AGPL v3. See THIRD_PARTY_NOTICES.md.
//

import CoreGraphics
import Foundation

enum PHTVCharacterOutputService {
    private typealias Sender = PHTVKeyEventSenderService
    private typealias Strategy = PHTVInputStrategyService

    /// Notion's code blocks apply what is typed once a frame (16 ms) and drop
    /// deletions that come within one.
    private static let notionCodeBlockGapUs: UInt32 = 40_000
    private static let commandSurfaceGapUs: UInt32 = 12_000

    // MARK: - Another word in its place

    /// Puts other letters in the place of the last ones.
    /// - Parameters:
    ///   - keyCode: the key that was pressed.
    ///   - endingKey: that key again when it ends the word, to come after it.
    /// - Returns: false when nothing was done and the key has to pass.
    static func replaceWord(
        with edit: PHTVEngineHookSnapshot, keyCode: UInt16, endingWith endingKey: PHTVPressedKey?,
        in target: PHTVKeyTarget, settings: PHTVRuntimeSettings
    ) -> Bool {
        let app = target.app
        if Strategy.passesKey(keyCode, deleting: edit.backspaceCount, adding: edit.newCharCount, in: app) { return false }
        let deletion = Strategy.deletion(
            of: edit.backspaceCount, in: app, isBrowser: target.isBrowser, at: target.place, keyCode: keyCode, kind: edit.extCode,
            expectsSuggestions: settings.fixRecommendBrowser != 0)
        if edit.backspaceCount > 0 { PHTVTypingContextDiagnostics.noteCorrection(in: target, preparation: deletion.preparation) }

        switch deletion.preparation {
        case .none: break
        case .placeholder: Sender.sendEmptyCharacter()
        case .selectingLastLetter:
            Sender.selectLastLetter()
            Sender.deleteSelection()
        }

        // A search field gets the deletion together with the new letters.
        let isRestore = edit.code == EngineSignalCode.restore || edit.code == EngineSignalCode.restoreAndStartNewSession
        let isCommandSurface = deletion.editor == .commandSurface
        if !app.shouldPostToHIDTap {
            switch deletion.editor {
            case .ordinary: Sender.sendBackspaces(deletion.count)
            case .commandSurface: Sender.sendBackspaces(deletion.count, gapUs: commandSurfaceGapUs)
            case .notionCodeBlock: deleteInNotionCodeBlock(deletion.count)
            }
        }

        if isCommandSurface, !isRestore {
            Sender.sendLetters(edit.letters, gapUs: commandSurfaceGapUs)
        } else if Strategy.sendsLetterByLetter(app: app, isRestore: isRestore, isSetting: settings.sendKeyStepByStep != 0) {
            Sender.sendLetters(edit.letters)
        } else {
            write(edit.letters, deleting: app.shouldPostToHIDTap ? deletion.count : 0, endingWith: isRestore ? endingKey : nil)
        }
        if isCommandSurface { holdNextKey(Strategy.commandSurfaceSettleUs) }
        return true
    }

    private static func deleteInNotionCodeBlock(_ count: Int32) {
        guard count > 0 else { return }
        // The editor takes a selection from Accessibility, and the new letters
        // take its place. The next key waits so that it cannot come in between.
        if PHTVFocusedText.selectBackward(Int(count)) { return holdNextKey(50_000) }
        Sender.postToHIDTapOnce()
        Sender.sendBackspaces(count, gapUs: notionCodeBlockGapUs)
    }

    private static func holdNextKey(_ microseconds: UInt64) {
        PHTVCliRuntimeStateService.scheduleBlock(forMicroseconds: microseconds, nowMachTime: mach_absolute_time())
    }

    // MARK: - Text

    /// Writes letters of the engine as text, in as few events as the app takes.
    /// - Parameter count: letters to delete first, where that has to happen in
    ///   the same step.
    private static func write(_ letters: [UInt32], deleting count: Int32 = 0, endingWith key: PHTVPressedKey? = nil) {
        let codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        let app = Sender.target.app
        let isComposite = codeTable == Int32(CodeTable.unicodeComposite.toIndex())
        let isUnicode = codeTable == Int32(CodeTable.unicode.toIndex())
        let forcePrecomposed = isComposite && app.shouldPostToHIDTap || (isUnicode || isComposite) && app.needsPrecomposedBatched
        var offset = 0
        var count = count

        repeat {
            let chunk = PHTVTextOutputEncoder.nextChunk(
                from: letters, sourceCount: letters.count, sourceOffset: offset, reversed: false,
                codeTable: codeTable, forcePrecomposed: forcePrecomposed)
            offset = chunk.nextSourceOffset
            chunk.syncKeyLengths.forEach { Sender.noteLetter(length: $0) }
            var text = chunk.units
            // The sign that ends the word goes with it, in the same event.
            if offset == letters.count, let sign = key?.character {
                text.append(sign)
                if EngineInputClassification.isDoubleCodeTable(codeTable) { Sender.noteLetter(length: 1) }
            }
            if forcePrecomposed {
                text = Array(String(decoding: text, as: UTF16.self).precomposedStringWithCanonicalMapping.utf16)
            }
            if app.shouldPostToHIDTap {
                if !PHTVFocusedText.replace(deleting: Int(count), with: String(decoding: text, as: UTF16.self)) {
                    Sender.sendBackspaces(count)
                    Sender.sendText(text)
                }
                count = 0
            } else {
                Sender.sendText(text)
            }
        } while offset < letters.count

        if let key, key.character == nil { Sender.sendKey(key) }
    }

    // MARK: - Shortcuts

    /// Puts the text of a shortcut in its place, and the key that ended it
    /// after that.
    static func expandShortcut(
        _ match: PHTVMacroLookup.Match, deleting count: Int32, endingWith key: PHTVPressedKey,
        in target: PHTVKeyTarget, settings: PHTVRuntimeSettings
    ) {
        let app = target.app, codeTable = PHTVEngineRuntimeFacade.currentCodeTable()
        let text = { PHTVEngineDataBridge.macroString(fromMacroData: match.content, codeTable: codeTable) }
        let isReplaced = app.shouldPostToHIDTap && match.type != .clipboard
            && PHTVFocusedText.replace(deleting: Int(count), with: text())
        if !isReplaced {
            // There may be a suggestion after the shortcut. What ended it is
            // not in the text yet.
            let deletion = Strategy.deletion(
                of: count, in: app, isBrowser: target.isBrowser, at: target.place, keyCode: KeyCode.noKey,
                kind: HookKeyKind.letter.rawValue, expectsSuggestions: settings.fixRecommendBrowser != 0)
            let hasPlaceholder = deletion.preparation != .none
            if hasPlaceholder { Sender.sendEmptyCharacter() }
            Sender.sendBackspaces(count + (hasPlaceholder ? 1 : 0))

            let isZalo = PHTVAppDetectionService.isZaloApp(app.bundleId) || target.place.isZalo
            if match.type == .clipboard {
                _ = Sender.sendPasteShortcut()
            } else if Strategy.pastesShortcut(length: match.content.count, isZalo: isZalo, codeTable: codeTable),
                      PHTVTransientTextInsertionService.insert(text()) {
                // Pasted.
            } else if Strategy.sendsShortcutLetterByLetter(app: app, isSetting: settings.sendKeyStepByStep != 0) {
                Sender.sendLetters(match.content)
            } else {
                write(match.content)
            }
        }
        // What was pasted is not known, so nothing typed later may change it.
        if match.type == .clipboard { engineResetInputSession() }

        // The key that ended the shortcut is part of the text too. Only Return
        // stays back in a launcher: it would open what was found for the
        // shortcut, not for its expansion.
        let opensResult = app.shouldPostToHIDTap && (key.engineCode == KeyCode.returnKey || key.engineCode == KeyCode.enter)
        if !opensResult { Sender.sendKey(key) }
    }
}
